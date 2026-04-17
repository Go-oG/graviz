import 'package:graviz/graviz.dart';

class SliderFilter extends Interaction {
  final Coord? coord;
  final NormalizedRange? xRange;
  final NormalizedRange? yRange;
  final bool transposed;
  final Duration wait;
  final bool leading;
  final bool trailing;

  bool _initialized = false;
  final Map<AxisDim, SliderFilterAction> _pendingActions = {};
  final Map<AxisDim, Throttler<SliderFilterAction>> _throttlers = {};

  SliderFilter({
    super.enable,
    super.events = const [],
    this.coord,
    this.xRange,
    this.yRange,
    this.transposed = false,
    this.wait = const Duration(milliseconds: 50),
    this.leading = true,
    this.trailing = true,
  });

  @override
  void onInit(Context context) {
    super.onInit(context);
    _initialized = true;

    if (xRange != null && !_pendingActions.containsKey(AxisDim.x)) {
      filter(AxisDim.x, xRange!, nativeEvent: false, initValue: true);
    }
    if (yRange != null && !_pendingActions.containsKey(AxisDim.y)) {
      filter(AxisDim.y, yRange!, nativeEvent: false, initValue: true);
    }
    if (_pendingActions.isNotEmpty) {
      final actions = _pendingActions.values.toList(growable: false);
      _pendingActions.clear();
      for (final action in actions) {
        _dispatchFilterAction(action);
      }
    }
  }

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      for (final throttler in _throttlers.values) {
        throttler.cancel();
      }
    }
  }

  @override
  void onDetach(Context context) {
    _initialized = false;
    _pendingActions.clear();
    for (final throttler in _throttlers.values) {
      throttler.dispose();
    }
    _throttlers.clear();
    super.onDetach(context);
  }

  void filter(AxisDim direction, NormalizedRange range, {bool nativeEvent = true, bool initValue = false}) {
    final action = SliderFilterAction(
      coord: coord,
      direction: direction,
      range: range,
      nativeEvent: nativeEvent,
      initValue: initValue,
      transposed: transposed,
    );

    if (!_initialized) {
      _pendingActions[direction] = action;
      return;
    }
    if (action.initValue) {
      _dispatchFilterAction(action);
      return;
    }
    _throttlerOf(direction)(action);
  }

  Throttler<SliderFilterAction> _throttlerOf(AxisDim direction) {
    return _throttlers.putIfAbsent(
      direction,
      () => Throttler(
        wait: wait,
        leading: leading,
        trailing: trailing,
        callback: _dispatchFilterAction,
      ),
    );
  }

  void _dispatchFilterAction(SliderFilterAction action) {
    if (!_initialized || !enable || isDisposed) {
      return;
    }
    dispatchAction(action);
  }
}
