import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class SliderView extends CoordControlView<SliderPart> {
  final SliderSpec config;
  double _resolvedViewSize = 0;

  late final Throttler<SliderEvent> _eventThrottler;
  ActionSubscription? _filterActionSubscription;
  SliderFilterAction? _pendingFilterAction;
  bool _filterReady = false;

  SliderView(Context context, this.config, {SliderDataSource? dataSource}) : super(context, dataSource) {
    _eventThrottler = Throttler(
      wait: config.notifyThrottleWait,
      leading: true,
      trailing: true,
      callback: (event) => context.dispatchEvent(event),
    );
    if (!config.isScrollbar) {
      final filterActionHandler = ProxyActionHandler(
        actionTypes: const [SliderFilterAction],
        call: _handleFilterAction,
      );
      _filterActionSubscription = context.actionDispatcher.addHandler(filterActionHandler);
    }
  }

  @override
  AxisDim get direction => config.direction;

  @override
  Align get align => config.align;

  @override
  double get controlSize => _resolvedViewSize;

  @override
  double get controlOffset => config.offset;

  @override
  double get controlPadding {
    if (!hasSize) return 0;
    final resolved = config.padding.resolve(isXAxis ? width : height);
    return resolved.isFinite && resolved > 0 ? resolved : 0.0;
  }

  @override
  double get minHitSize {
    final resolved = config.minHitSize.resolve(controlSize);
    return resolved.isFinite && resolved > 0 ? resolved : 0.0;
  }

  @override
  double get trackThickness {
    final resolved = config.trackSize.resolve(controlSize);
    return resolved.isFinite && resolved > 0 ? resolved : 0.0;
  }

  @override
  SliderPart get trackPart => SliderPart.track;

  @override
  SliderPart get rangePart => SliderPart.selection;

  @override
  double get minimumRange => config.minRangeRatio;

  Rect get selectionRect => _selectionRectOf(rangeForPaint(sliderState));

  Rect get startHandleRect => _handleRect(rangeForPaint(sliderState).start.value);

  Rect get endHandleRect => _handleRect(rangeForPaint(sliderState).end.value);

  Rect get thumbRect => selectionRect;

  @override
  void dispose() {
    _filterReady = false;
    _pendingFilterAction = null;
    _filterActionSubscription?.dispose();
    _filterActionSubscription = null;
    _eventThrottler.dispose();
    super.dispose();
  }

  HandleResult _handleFilterAction(Context c, ChartAction action) {
    if (action is! SliderFilterAction || !_canHandleFilterAction(action)) {
      return HandleResult.continuance;
    }
    if (!_filterReady) {
      _pendingFilterAction = action;
      return HandleResult.stopped;
    }
    return _applyFilterAction(c, action);
  }

  HandleResult _applyFilterAction(Context c, SliderFilterAction action) {
    final target = c.viewManager.coordViewOf(dataSource.controlCoord);
    if (target == null) {
      return HandleResult.continuance;
    }
    final range = normalizeRange(
      action.range.minValue.value,
      action.range.maxValue.value,
      minRange: config.minRangeRatio,
    );
    if (range == null) {
      return HandleResult.stopped;
    }

    final targetDirection = _filterVisualDirection(action);
    final viewport = target.viewportOf(targetDirection);
    target.viewport.batch(() {
      InteractionUtil.expandViewportMaxZoom(viewport, range);
      viewport.zoomToRange(range);
    });
    c.dispatchEvent(
      SliderFilterEvent(
        coord: target.coord,
        direction: targetDirection,
        range: range,
        nativeEvent: action.nativeEvent,
        initValue: action.initValue,
      ),
    );
    return HandleResult.stopped;
  }

  @override
  void applyInitialRange() {
    _filterReady = true;
    final pending = _pendingFilterAction;
    if (pending == null) {
      super.applyInitialRange();
      return;
    }
    _pendingFilterAction = null;
    _applyFilterAction(context, pending);
  }

  bool _canHandleFilterAction(SliderFilterAction action) {
    if (config.isScrollbar) {
      return false;
    }
    final actionCoord = action.coord;
    final controlCoord = dataSource.controlCoord;
    if (actionCoord != null && !(identical(actionCoord, controlCoord) || actionCoord == controlCoord)) {
      return false;
    }
    return _filterVisualDirection(action) == visualDirection;
  }

  AxisDim _filterVisualDirection(SliderFilterAction action) {
    if (action.transposed) {
      return action.direction.transposed;
    }
    return dataSource.controlCoord.isTransposed ? action.direction.transposed : action.direction;
  }

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final crossSize = isXAxis ? heightSpec.size : widthSpec.size;
    final resolved = config.viewSize.resolve(crossSize);
    _resolvedViewSize = resolved.isFinite && resolved > 0 ? resolved : 0.0;
    return super.onMeasure(reason, widthSpec, heightSpec);
  }

  @override
  bool interactionEnabled(SliderState state) {
    return config.interactive && (config.isScrollbar ? state.scrollEnabled : state.zoomEnabled);
  }

  @override
  bool canUpdateDrag(SliderPart part) {
    return switch (part) {
      SliderPart.selection => config.selectionDraggable,
      SliderPart.startHandle || SliderPart.endHandle => config.handlesDraggable,
      SliderPart.track => false,
    };
  }

  @override
  void drawControl(Canvas2 canvas, SliderState state, SliderPart? hoveredPart, SliderPart? activePart) {
    final track = trackRect;
    final range = rangeForPaint(state);
    const DefaultSliderBuilder().draw(
      canvas,
      SliderBuildContext(
        spec: config,
        state: state,
        trackRect: track,
        selectionRect: _selectionRectOf(range, track: track),
        startHandleRect: _handleRect(range.start.value, track: track),
        endHandleRect: _handleRect(range.end.value, track: track),
        hoveredPart: hoveredPart,
        activePart: activePart,
      ),
    );
  }

  @override
  NormalizedRange? initialRangeOf(SliderState state) {
    final values = config.initValue;
    if (values.length < 2) {
      return null;
    }
    return normalizeRange(values.first, values.last, minRange: config.minRangeRatio);
  }

  @override
  SliderPart? hitPart(Offset local) {
    final track = trackRect;
    if (!track.isFinite || track.isEmpty) {
      return null;
    }
    final range = rangeForPaint(sliderState);
    if (config.handle != null && config.handlesDraggable) {
      final startRect = _handleRect(range.start.value, track: track);
      final endRect = _handleRect(range.end.value, track: track);
      final hitStart = hitRect(startRect).contains(local);
      final hitEnd = hitRect(endRect).contains(local);
      if (hitStart && hitEnd) {
        final distStart = (mainOf(local) - mainOf(startRect.center)).abs();
        final distEnd = (mainOf(local) - mainOf(endRect.center)).abs();
        if ((distStart - distEnd).abs() <= 1e-6) {
          if (range.start.value <= 0 && range.end.value < 1) {
            return SliderPart.endHandle;
          }
          if (range.end.value >= 1 && range.start.value > 0) {
            return SliderPart.startHandle;
          }
          final mid = (mainOf(startRect.center) + mainOf(endRect.center)) / 2;
          return mainOf(local) >= mid ? SliderPart.endHandle : SliderPart.startHandle;
        }
        return distStart < distEnd ? SliderPart.startHandle : SliderPart.endHandle;
      }
      if (hitStart) return SliderPart.startHandle;
      if (hitEnd) return SliderPart.endHandle;
    }
    if (hitRect(_selectionRectOf(range, track: track)).contains(local)) {
      return config.selectionDraggable ? SliderPart.selection : null;
    }
    if (config.trackBehavior != SliderTrackBehavior.none && hitRect(track).contains(local)) {
      return SliderPart.track;
    }
    return null;
  }

  @override
  NormalizedRange? rangeForDrag(SliderPart part, NormalizedRange range, double delta) {
    final start = range.start.value;
    final end = range.end.value;
    return switch (part) {
      SliderPart.startHandle => _moveStartHandle(start, end, delta),
      SliderPart.endHandle => _moveEndHandle(start, end, delta),
      SliderPart.selection => moveRange(range, delta),
      SliderPart.track => null,
    };
  }

  @override
  void applyTargetRange({
    required SliderActionPhase phase,
    required SliderPart part,
    required NormalizedRange targetRange,
    required Offset local,
    required SliderState state,
  }) {
    final action = config.actionBuilder.build(
      _actionContext(phase: phase, part: part, targetRange: targetRange, local: local, state: state),
    );
    if (action != null) {
      context.dispatchAction(context, action);
    }
  }

  @override
  void notifyRange({
    required SliderActionPhase phase,
    required SliderPart part,
    required NormalizedRange targetRange,
    required Offset local,
    required SliderState state,
  }) {
    final event = SliderEvent(
      details: _actionContext(phase: phase, part: part, targetRange: targetRange, local: local, state: state),
    );
    if (phase == SliderActionPhase.update) {
      _eventThrottler(event);
      return;
    }
    if (phase == SliderActionPhase.end) {
      _eventThrottler.flush();
    } else {
      _eventThrottler.cancel();
    }
    context.dispatchEvent(event);
  }

  SliderActionContext _actionContext({
    required SliderActionPhase phase,
    required SliderPart part,
    required NormalizedRange targetRange,
    required Offset local,
    required SliderState state,
  }) {
    return SliderActionContext(
      spec: config,
      coord: dataSource.controlCoord,
      visualDirection: visualDirection,
      state: state,
      phase: phase,
      part: part,
      targetRange: targetRange,
      localPosition: local,
    );
  }

  Rect _selectionRectOf(NormalizedRange range, {Rect? track}) {
    final trackSize = trackThickness;
    final handleSize = config.handle?.handleSize ?? 0;
    final crossSize = config.isScrollbar
        ? math.min(controlSize, trackSize)
        : math.min(controlSize, math.max(trackSize, handleSize / 2));
    return _rangeRectOnTrack(track ?? trackRect, range, crossSize);
  }

  Rect _rangeRectOnTrack(Rect track, NormalizedRange range, double crossSize) {
    if (track.isEmpty) {
      return Rect.zero;
    }
    final length = mainTrackLength(track);
    final start = mainTrackStart(track) + length * range.start.value;
    final end = mainTrackStart(track) + length * range.end.value;
    final safeCross = math.max(0.0, crossSize);
    if (isXAxis) {
      final top = track.center.dy - safeCross / 2;
      return Rect.fromLTRB(start, top, end, top + safeCross);
    }
    final left = track.center.dx - safeCross / 2;
    return Rect.fromLTRB(left, start, left + safeCross, end);
  }

  Rect _handleRect(double value, {Rect? track}) {
    final handle = config.handle;
    if (handle == null) {
      return Rect.zero;
    }
    final resolvedTrack = track ?? trackRect;
    if (resolvedTrack.isEmpty) {
      return Rect.zero;
    }
    final main = mainTrackStart(resolvedTrack) + mainTrackLength(resolvedTrack) * value.clamp(0.0, 1.0).toDouble();
    final size = handle.handleSize;
    if (isXAxis) {
      return Rect.fromCenter(center: Offset(main, resolvedTrack.center.dy), width: size, height: size);
    }
    return Rect.fromCenter(center: Offset(resolvedTrack.center.dx, main), width: size, height: size);
  }

  static const double _minPositiveSpan = 1e-6;

  NormalizedRange? _moveStartHandle(double start, double end, double delta) {
    if (!start.isFinite || !end.isFinite || !delta.isFinite || !config.minRangeRatio.isFinite) {
      return null;
    }
    final configuredMin = config.minRangeRatio.clamp(0.0, 1.0).toDouble();
    final currentSpan = math.max(0.0, end - start);
    final effectiveMin = math.min(math.max(configuredMin, _minPositiveSpan), math.max(currentSpan, _minPositiveSpan));
    final maxStart = math.max(0.0, end - effectiveMin);
    final nextStart = (start + delta).clamp(0.0, maxStart).toDouble();
    if (end <= nextStart) {
      return null;
    }
    return NormalizedRange.of(nextStart, end);
  }

  NormalizedRange? _moveEndHandle(double start, double end, double delta) {
    if (!start.isFinite || !end.isFinite || !delta.isFinite || !config.minRangeRatio.isFinite) {
      return null;
    }
    final configuredMin = config.minRangeRatio.clamp(0.0, 1.0).toDouble();
    final currentSpan = math.max(0.0, end - start);
    final effectiveMin = math.min(math.max(configuredMin, _minPositiveSpan), math.max(currentSpan, _minPositiveSpan));
    final minEnd = math.min(1.0, start + effectiveMin);
    final nextEnd = (end + delta).clamp(minEnd, 1.0).toDouble();
    if (nextEnd <= start) {
      return null;
    }
    return NormalizedRange.of(start, nextEnd);
  }
}
