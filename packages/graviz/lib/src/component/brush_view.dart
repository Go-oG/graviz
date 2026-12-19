import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class BrushView extends ViewNode with ActionHandler, DisposerMixin {
  Brush? brush;
  BrushState _state = BrushState.idle;
  final Path _maskPath = Path();

  BrushView(super.context) {
    addDispose(context.actionDispatcher.addHandler(this));
  }

  BrushState get state => _state;

  BrushSelection? get selection => _state.selection;

  @override
  int get priority => Priority.highest.value;

  bool get visible => _state.phase != BrushPhase.idle || _state.hasSelection;

  @override
  bool canHandleAction(Context c, BrushAction action) => identical(action.coord, parent);

  @override
  List<Type> get supportActionType => [BrushAction];

  @override
  HandleResult handleAction(Context c, BrushAction action) {
    final op = action.op;
    if (op == BrushOp.start) {
      _onStart(c, action);
      return HandleResult.stopped;
    }
    if (op == BrushOp.update) {
      _onUpdate(c, action);
      return HandleResult.stopped;
    }
    if (op == BrushOp.end) {
      _onEnd(c, action);
      return HandleResult.stopped;
    }
    if (op == BrushOp.clear) {
      _onClear(c, action);
      return HandleResult.stopped;
    }
    return HandleResult.continuance;
  }

  CoordView get coord => parent as CoordView;

  void _onStart(Context c, BrushAction action) {
    if (!hasSize) return;
    final oldDirty = _currentDirtyRect();
    brush = action.brush;
    final selection = _selectionFromGlobalRect(action.brush.mode, action.globalRect);
    _state = BrushState(
      phase: BrushPhase.brushing,
      anchorLocal: selection.localRect.topLeft,
      focusLocal: selection.localRect.bottomRight,
      selection: selection,
    );
    _repaintDirty(oldDirty);
    if (action.notifyEvent) {
      c.dispatchEvent(BrushEvent(op: BrushOp.start, source: EventSource.program, brush: action.brush));
    }
  }

  void _onUpdate(Context c, BrushAction action) {
    if (!hasSize) return;
    final oldDirty = _currentDirtyRect();
    brush = action.brush;
    final selection = _selectionFromGlobalRect(action.brush.mode, action.globalRect);
    _state = _state.copyWith(
      phase: BrushPhase.brushing,
      focusLocal: selection.localRect.bottomRight,
      selection: selection,
    );

    _repaintDirty(oldDirty);
    if (action.notifyEvent && action.brush.emitChangeDuringUpdate) {
      c.dispatchEvent(BrushEvent(source: EventSource.program, op: BrushOp.update, brush: action.brush));
    }
  }

  void _onEnd(Context c, BrushAction action) {
    if (!hasSize) return;
    final oldDirty = _currentDirtyRect();
    brush = action.brush;
    final selection = _selectionFromGlobalRect(action.brush.mode, action.globalRect);
    final valid = _isValidSelection(action.brush, selection);
    _state = _state.copyWith(
      phase: BrushPhase.finished,
      focusLocal: selection.localRect.bottomRight,
      selection: valid ? selection : null,
      clearSelection: !valid,
    );
    _repaintDirty(oldDirty);
    if (!action.notifyEvent) {
      return;
    }
    c.dispatchEvent(BrushEvent(source: EventSource.program, op: BrushOp.end, brush: action.brush));
  }

  void _onClear(Context c, BrushAction action) {
    final hadSelection = _state.hasSelection || _state.isBrushing;
    final oldDirty = _currentDirtyRect();
    _state = BrushState.idle;
    if (!hadSelection) return;

    if (hasSize) {
      _repaintDirty(oldDirty);
    }
    if (action.notifyEvent) {
      c.dispatchEvent(BrushEvent(op: BrushOp.clear, source: EventSource.program, brush: action.brush));
    }
  }

  void clear(Context c, Brush brush, {EventSource source = EventSource.program}) {
    _onClear(c, BrushAction(op: BrushOp.clear, brush: brush, globalRect: Rect.zero, coord: coord));
  }

  Offset _clampLocal(Offset local) {
    final b = selfBox;
    return Offset(local.dx.clamp(b.left, b.right), local.dy.clamp(b.top, b.bottom));
  }

  BrushSelection _selectionFromGlobalRect(BrushMode mode, Rect globalRect) {
    return _buildSelection(
      mode,
      _clampLocal(globalToLocal(globalRect.topLeft, includeScroll: false)),
      _clampLocal(globalToLocal(globalRect.bottomRight, includeScroll: false)),
    );
  }

  BrushSelection _buildSelection(BrushMode mode, Offset a, Offset b) {
    late Rect localRect;
    switch (mode) {
      case BrushMode.xy:
        localRect = Rect.fromLTRB(m.min(a.dx, b.dx), m.min(a.dy, b.dy), m.max(a.dx, b.dx), m.max(a.dy, b.dy));
        break;
      case BrushMode.x:
        localRect = Rect.fromLTRB(m.min(a.dx, b.dx), selfBox.top, m.max(a.dx, b.dx), selfBox.bottom);
        break;
      case BrushMode.y:
        localRect = Rect.fromLTRB(selfBox.left, m.min(a.dy, b.dy), selfBox.right, m.max(a.dy, b.dy));
        break;
    }

    //  localRect = coord.clampRectToLocalBounds(localRect);

    final globalRect = localRect.shift(globalOffset);
    return BrushSelection(localRect: localRect, globalRect: globalRect, mode: mode);
  }

  bool _isValidSelection(Brush brush, BrushSelection selection) {
    switch (brush.mode) {
      case BrushMode.xy:
        return selection.localRect.width >= brush.minSelectionSize &&
            selection.localRect.height >= brush.minSelectionSize;
      case BrushMode.x:
        return selection.localRect.width >= brush.minSelectionSize;
      case BrushMode.y:
        return selection.localRect.height >= brush.minSelectionSize;
    }
  }

  Rect? _currentDirtyRect() {
    if (!hasSize) return null;
    final selection = _state.selection;
    final brush = this.brush;
    if (selection == null || selection.isEmpty || brush == null) {
      return null;
    }
    // 遮罩覆盖整个 selfBox（含选区外区域），脏区需覆盖 selfBox 避免局部重绘残留遮罩
    return selfBox;
  }

  void _repaintDirty(Rect? oldDirty) {
    final nextDirty = _currentDirtyRect();
    final dirty = _mergeDirty(oldDirty, nextDirty);
    if (dirty == null || dirty.isEmpty) {
      return;
    }
    repaint(dirty: [dirty]);
  }

  Rect? _mergeDirty(Rect? a, Rect? b) {
    if (a == null) {
      return b;
    }
    if (b == null) {
      return a;
    }
    return a.expandToInclude(b);
  }

  @override
  void onDraw(Canvas2 canvas) {
    final selection = _state.selection;
    final brush = this.brush;
    if (selection == null || selection.isEmpty || brush == null) return;
    final rect = selection.localRect;
    final style = brush.style;
    _paintMask(canvas, rect, brush, style);
    _paintHandles(canvas, rect, brush, style);
  }

  void _paintMask(Canvas2 canvas, Rect selectionRect, Brush brush, PaintStyle style) {
    final bounds = selfBox;
    final painter = brush.maskPainter;
    if (painter != null) {
      painter(canvas, bounds, selectionRect, brush);
      return;
    }
    _maskPath
      ..reset()
      ..addRect(bounds)
      ..addRect(selectionRect)
      ..fillType = PathFillType.evenOdd;

    final shader = style.fillGradient?.createShader(bounds);
    canvas.drawPath(_maskPath, style.asPaint(false, shader: shader));
  }

  void _paintHandles(Canvas2 canvas, Rect rect, Brush brush, PaintStyle style) {
    final painter = brush.handlesPainter;
    if (painter != null) {
      painter(canvas, rect, brush);
      return;
    }
    if (brush.mode == BrushMode.x || brush.mode == BrushMode.y) {
      return;
    }
    final paint = style.asPaint(true, shader: style.strokeGradient?.createShader(rect));
    final radius = brush.handleRadius;
    canvas.drawCircle(rect.topLeft, radius, paint);
    canvas.drawCircle(rect.topRight, radius, paint);
    canvas.drawCircle(rect.bottomLeft, radius, paint);
    canvas.drawCircle(rect.bottomRight, radius, paint);
  }
}

enum BrushPhase { idle, brushing, finished }

class BrushSelection extends DomainRangeSelection {
  final Rect localRect;
  final Rect globalRect;
  final BrushMode mode;

  final CoordView? coord;

  /// 回调中的命中快照，折线、面积图按顶点返回叶节点。
  final List<LeafElement> elements;
  final List<Datum> datums;
  final Map<Mark, DomainRangeSelection> domains;
  final Map<(Mark, AxisDim), (Object?, Object?)> _ranges;

  const BrushSelection({
    required this.localRect,
    required this.globalRect,
    required this.mode,
    this.coord,
    this.elements = const [],
    this.datums = const [],
    this.domains = const {},
    super.domainX = NormalizedRange.full,
    super.domainY = NormalizedRange.full,
    Map<(Mark, AxisDim), (Object?, Object?)> ranges = const {},
  }) : _ranges = ranges;

  /// 选区端点在指定图层上的数据值，时间轴返回 DateTime，分类轴返回类别。
  (Object?, Object?)? rangeOf(Mark mark, AxisDim axis) => _ranges[(mark, axis)];

  bool get isEmpty => localRect.isEmpty;

  double get xMin => localRect.left;

  double get xMax => localRect.right;

  double get yMin => localRect.top;

  double get yMax => localRect.bottom;

  @override
  String toString() {
    return 'BrushSelection(mode: $mode, local: $localRect, global: $globalRect)';
  }
}

class BrushState {
  final BrushPhase phase;
  final Offset? anchorLocal;
  final Offset? focusLocal;
  final BrushSelection? selection;

  const BrushState({required this.phase, this.anchorLocal, this.focusLocal, this.selection});

  static const idle = BrushState(phase: BrushPhase.idle);

  bool get isBrushing => phase == BrushPhase.brushing;

  bool get hasSelection => selection != null && !selection!.isEmpty;

  BrushState copyWith({
    BrushPhase? phase,
    Offset? anchorLocal,
    Offset? focusLocal,
    bool clearAnchor = false,
    bool clearFocus = false,
    BrushSelection? selection,
    bool clearSelection = false,
  }) {
    return BrushState(
      phase: phase ?? this.phase,
      anchorLocal: clearAnchor ? null : (anchorLocal ?? this.anchorLocal),
      focusLocal: clearFocus ? null : (focusLocal ?? this.focusLocal),
      selection: clearSelection ? null : (selection ?? this.selection),
    );
  }
}
