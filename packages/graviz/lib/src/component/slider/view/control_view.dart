import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 坐标系范围控件的共享布局和交互流程
abstract class CoordControlView<P> extends ViewNode with ViewGestureMixin {
  final SliderDataSource? _dataSource;
  _RangeDrag<P>? _drag;
  P? _hoveredPart;
  P? _activePart;
  late final FrameCoalescer<Offset> _dragCoalescer = FrameCoalescer(
    callback: _applyDragPosition,
  );

  CoordControlView(super.context, [this._dataSource]) {
    zIndex = Priority.highest.value;
  }

  @override
  void dispose() {
    _dragCoalescer.dispose();
    _clearDrag();
    super.dispose();
  }

  AxisDim get direction;

  Align get align;

  double get controlSize;

  double get controlOffset;

  double get controlPadding;

  double get minHitSize;

  double get trackThickness;

  P get trackPart;

  P get rangePart;

  double get minimumRange => 0;

  bool interactionEnabled(SliderState state);

  P? hitPart(Offset local);

  bool canStartDrag(P part) => true;

  bool canUpdateDrag(P part) => true;

  NormalizedRange? initialRangeOf(SliderState state);

  NormalizedRange? rangeForDrag(P part, NormalizedRange range, double delta);

  void applyTargetRange({
    required SliderActionPhase phase,
    required P part,
    required NormalizedRange targetRange,
    required Offset local,
    required SliderState state,
  });

  void notifyRange({
    required SliderActionPhase phase,
    required P part,
    required NormalizedRange targetRange,
    required Offset local,
    required SliderState state,
  }) {}

  void drawControl(Canvas2 canvas, SliderState state, P? hoveredPart, P? activePart);

  SliderDataSource get dataSource {
    final source = _dataSource;
    if (source != null) {
      return source;
    }
    final owner = parent;
    if (owner is SliderDataSource) {
      return owner as SliderDataSource;
    }
    throw StateError('CartesianControlView requires a CartesianControlDataSource');
  }

  SliderState get sliderState => dataSource.sliderStateOf(direction);

  NormalizedRange rangeForPaint(SliderState state) => _drag?.targetRange ?? state.range;

  bool get isAlignToEnd => align == Align.end;

  AxisDim get visualDirection {
    if (!dataSource.controlCoord.isTransposed) {
      return direction;
    }
    return direction == AxisDim.x ? AxisDim.y : AxisDim.x;
  }

  bool get isXAxis => visualDirection.isX;

  @override
  GestureNode onBuildGestureNode() => _SliderGestureNode(this);

  @override
  void onCreated() {
    super.onCreated();
    registerGestureHover();
    registerGestureTap();
    registerGestureScroll();
  }

  @override
  bool hitTest(Context c, Offset globalOffset) {
    if (isNodeDisposed || !hasSize || !isInteractive || !interactionEnabled(sliderState)) {
      return false;
    }
    final local = globalToLocal(globalOffset, includeScroll: false);
    return hitPart(local) != null;
  }

  @override
  void onGestureTap(GestureEvent event) {
    final state = sliderState;
    if (!interactionEnabled(state)) {
      return;
    }
    final local = globalToLocal(event.position, includeScroll: false);
    final hit = hitPart(local);
    if (hit == null || hit != trackPart || !canStartDrag(hit)) {
      return;
    }
    final next = _rangeCenteredAt(local, state.range);
    if (next == null || next == state.range) {
      return;
    }
    applyTargetRange(phase: SliderActionPhase.start, part: hit, targetRange: next, local: local, state: state);
    notifyRange(phase: SliderActionPhase.start, part: hit, targetRange: next, local: local, state: state);
    applyTargetRange(phase: SliderActionPhase.end, part: hit, targetRange: next, local: local, state: state);
    notifyRange(phase: SliderActionPhase.end, part: hit, targetRange: next, local: local, state: state);
    repaint(dirty: [selfBox]);
  }

  @override
  void onGestureHoverStart(GestureEvent event) => _updateHoveredPart(event);

  @override
  void onGestureHoverUpdate(GestureEvent event) => _updateHoveredPart(event);

  @override
  void onGestureHoverEnd(GestureEvent event) {
    if (_hoveredPart == null) {
      return;
    }
    _hoveredPart = null;
    repaint(dirty: [selfBox]);
  }

  @override
  void onGestureScrollStart(GestureEvent event) {
    _dragCoalescer.cancel();
    final state = sliderState;
    if (!interactionEnabled(state)) {
      _clearDrag();
      return;
    }
    final local = globalToLocal(event.position, includeScroll: false);
    final hit = hitPart(local);
    if (hit == null || !canStartDrag(hit)) {
      _clearDrag();
      return;
    }

    var targetRange = state.range;
    if (hit == trackPart) {
      final next = _rangeCenteredAt(local, state.range);
      if (next == null) {
        _clearDrag();
        return;
      }
      targetRange = next;
    }

    final activePart = hit == trackPart ? rangePart : hit;
    _activePart = activePart;
    _drag = _RangeDrag(part: activePart, main: mainOf(local), range: targetRange, targetRange: targetRange);
    applyTargetRange(phase: SliderActionPhase.start, part: hit, targetRange: targetRange, local: local, state: state);
    notifyRange(phase: SliderActionPhase.start, part: hit, targetRange: targetRange, local: local, state: state);
    repaint(dirty: [selfBox]);
  }

  @override
  void onGestureScrollUpdate(GestureEvent event) {
    final drag = _drag;
    if (drag == null || !canUpdateDrag(drag.part)) {
      return;
    }
    _dragCoalescer.call(event.position);
  }

  void _applyDragPosition(Offset globalPosition) {
    final drag = _drag;
    if (drag == null || !isCreated || !canUpdateDrag(drag.part)) {
      return;
    }
    final state = sliderState;
    if (!interactionEnabled(state)) {
      _clearDrag();
      repaint(dirty: [selfBox]);
      return;
    }
    final trackLength = mainTrackLength(trackRect);
    if (trackLength <= 0) {
      return;
    }
    final local = globalToLocal(globalPosition, includeScroll: false);
    final delta = (mainOf(local) - drag.main) / trackLength;
    if (!delta.isFinite) {
      return;
    }
    final range = rangeForDrag(drag.part, drag.range, delta);
    if (range == null || range == drag.targetRange) {
      return;
    }
    drag.targetRange = range;
    applyTargetRange(phase: SliderActionPhase.update, part: drag.part, targetRange: range, local: local, state: state);
    notifyRange(phase: SliderActionPhase.update, part: drag.part, targetRange: range, local: local, state: state);
    repaint(dirty: [selfBox]);
  }

  @override
  void onGestureScrollEnd(GestureEvent event) {
    _dragCoalescer.flush();
    final drag = _drag;
    if (drag == null) {
      return;
    }
    final state = sliderState;
    final local = globalToLocal(event.position, includeScroll: false);
    applyTargetRange(
      phase: SliderActionPhase.end,
      part: drag.part,
      targetRange: drag.targetRange,
      local: local,
      state: state,
    );
    notifyRange(
      phase: SliderActionPhase.end,
      part: drag.part,
      targetRange: drag.targetRange,
      local: local,
      state: state,
    );
    _clearDrag();
    repaint(dirty: [selfBox]);
  }

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    if (isXAxis) {
      return Size(widthSpec.size, controlSize);
    }
    return Size(controlSize, heightSpec.size);
  }

  @override
  void onDraw(Canvas2 canvas) {
    drawControl(canvas, sliderState, _hoveredPart, _activePart);
  }

  void applyInitialRange() {
    final state = sliderState;
    final range = initialRangeOf(state);
    if (range == null) {
      return;
    }
    applyTargetRange(
      phase: SliderActionPhase.initial,
      part: rangePart,
      targetRange: range,
      local: Offset.zero,
      state: state,
    );
    notifyRange(
      phase: SliderActionPhase.initial,
      part: rangePart,
      targetRange: range,
      local: Offset.zero,
      state: state,
    );
  }

  Rect get trackRect {
    if (!hasSize) {
      return Rect.zero;
    }
    if (isXAxis) {
      final len = math.max(0.0, width - controlPadding * 2);
      final trackHeight = math.min(controlSize, trackThickness);
      return Rect.fromLTWH(controlPadding, (height - trackHeight) / 2, len, trackHeight);
    }

    final len = math.max(0.0, height - controlPadding * 2);
    final trackWidth = math.min(controlSize, trackThickness);
    return Rect.fromLTWH((width - trackWidth) / 2, controlPadding, trackWidth, len);
  }

  Rect rangeRect(NormalizedRange range, double crossSize, {double minMainSize = 0}) {
    final track = trackRect;
    final start = range.start.value.clamp(0.0, 1.0).toDouble();
    final end = range.end.value.clamp(0.0, 1.0).toDouble();
    final mainSize = isXAxis ? track.width : track.height;
    var a = mainSize * start;
    var b = mainSize * end;

    if (minMainSize > 0 && b - a < minMainSize) {
      final center = (a + b) / 2;
      final half = minMainSize / 2;
      a = (center - half).clamp(0.0, math.max(0.0, mainSize - minMainSize)).toDouble();
      b = math.min(mainSize, a + minMainSize);
    }

    if (isXAxis) {
      final top = track.center.dy - crossSize / 2;
      return Rect.fromLTWH(track.left + a, top, math.max(0.0, b - a), crossSize);
    }

    final left = track.center.dx - crossSize / 2;
    return Rect.fromLTWH(left, track.top + a, crossSize, math.max(0.0, b - a));
  }

  double mainOf(Offset local) => isXAxis ? local.dx : local.dy;

  double mainTrackStart(Rect track) => isXAxis ? track.left : track.top;

  double mainTrackLength(Rect track) => isXAxis ? track.width : track.height;

  NormalizedRange? normalizeRange(double start, double end, {double minRange = 0}) {
    if (!start.isFinite || !end.isFinite || !minRange.isFinite) {
      return null;
    }
    var a = start.clamp(0.0, 1.0).toDouble();
    var b = end.clamp(0.0, 1.0).toDouble();
    if (b < a) {
      final tmp = a;
      a = b;
      b = tmp;
    }
    final min = minRange.clamp(0.0, 1.0).toDouble();
    if (b - a < min) {
      b = math.min(1.0, a + min);
      a = math.max(0.0, b - min);
    }
    if (b <= a) {
      return null;
    }
    return NormalizedRange.of(a, b);
  }

  Rect hitRect(Rect rect) {
    if (!rect.isFinite || rect.isEmpty) {
      return Rect.zero;
    }
    final dx = math.max(0.0, (minHitSize - rect.width) / 2);
    final dy = math.max(0.0, (minHitSize - rect.height) / 2);
    return Rect.fromLTRB(rect.left - dx, rect.top - dy, rect.right + dx, rect.bottom + dy);
  }

  NormalizedRange? moveRange(NormalizedRange range, double delta) {
    if (!delta.isFinite) {
      return null;
    }
    final span = (range.end.value - range.start.value).clamp(0.0, 1.0).toDouble();
    if (!span.isFinite || span <= 0) {
      return null;
    }
    final nextStart = (range.start.value + delta).clamp(0.0, 1.0 - span).toDouble();
    final nextEnd = (nextStart + span).clamp(0.0, 1.0).toDouble();
    if (nextEnd <= nextStart) {
      return null;
    }
    return NormalizedRange.of(nextStart, nextEnd);
  }

  NormalizedRange? _rangeCenteredAt(Offset local, NormalizedRange range) {
    final track = trackRect;
    final trackLength = mainTrackLength(track);
    if (trackLength <= 0) {
      return null;
    }
    final span = range.end.value - range.start.value;
    final pos = ((mainOf(local) - mainTrackStart(track)) / trackLength).clamp(0.0, 1.0).toDouble();
    return moveRange(NormalizedRange.of(0, span), pos - span / 2);
  }

  void _updateHoveredPart(GestureEvent event) {
    final local = globalToLocal(event.position, includeScroll: false);
    final next = hitPart(local);
    if (next == _hoveredPart) {
      return;
    }
    _hoveredPart = next;
    repaint(dirty: [selfBox]);
  }

  void _clearDrag() {
    _drag = null;
    _activePart = null;
  }
}

class _RangeDrag<P> {
  final P part;
  final double main;
  final NormalizedRange range;
  NormalizedRange targetRange;

  _RangeDrag({required this.part, required this.main, required this.range, required this.targetRange});
}

class _SliderGestureNode extends GestureNode {
  final CoordControlView<Object?> view;

  _SliderGestureNode(this.view) : super(priority: Priority.highest, dragBehavior: GestureDragBehavior.captureOnStart);

  @override
  bool hitTest(Context c, Offset globalOffset) => view.hitTest(c, globalOffset);

  @override
  bool intercept(Context c, Offset globalOffset) => true;
}
