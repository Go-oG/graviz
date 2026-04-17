import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

class BrushController implements Disposable {
  final VoidFun1<Rect?> stateCallback;
  final Rect extent;
  final BrushMode mode;
  final BrushHitTester hitTester;
  final double minWidth;
  final double minHeight;

  Offset? _start;
  Offset? _moveStart;
  Rect? _dragOriginRect;
  Rect? _rect;

  BrushHitPart _activePart = BrushHitPart.none;
  bool _creating = false;

  BrushController({required this.stateCallback, required this.extent, required this.mode, required this.hitTester, this.minWidth = 2, this.minHeight = 2});

  Rect? get rect => _rect;

  bool get hasBrush => _rect != null;

  BrushHitPart get activePart => _activePart;

  bool get creating => _creating;

  BrushHitTestResult hitTest(Offset globalOffset) {
    return hitTester.hitTest(_rect, globalOffset);
  }

  void start(Offset globalOffset, {BrushHitPart? part}) {
    final hit = part ?? hitTest(globalOffset).part;
    _activePart = hit;

    final shouldCreate = _rect == null || hit == BrushHitPart.background || hit == BrushHitPart.none;

    if (shouldCreate) {
      _creating = true;
      _moveStart = null;
      _dragOriginRect = null;
      _start = globalOffset;

      final nextRect = BrushUtil.applyBrushMode(BrushUtil.normalizeBrushRect(globalOffset, globalOffset, extent), extent, mode);
      _setRect(nextRect);
      return;
    }

    _creating = false;
    _start = null;
    _moveStart = globalOffset;
    _dragOriginRect = _rect;
  }

  Rect? update(Offset globalOffset) {
    if (_start == null && _rect == null) return _rect;

    // create
    if (_moveStart == null) {
      final start = _start;
      if (start == null) return _rect;

      final rect = BrushUtil.applyBrushMode(BrushUtil.normalizeBrushRect(start, globalOffset, extent), extent, mode);
      _setRect(rect);
      return _rect;
    }

    final originRect = _dragOriginRect ?? _rect;
    if (originRect == null) return null;

    // move：基于起手选区和起手点计算总偏移，消除触边回拉漂移和浮点累计误差
    if (_activePart == BrushHitPart.selection) {
      final delta = globalOffset - _moveStart!;
      final moved = BrushUtil.clampRectToExtent(originRect.shift(delta), extent);
      _setRect(moved);
      return _rect;
    }

    // resize：基于起手固定锚边计算，跨对边翻转时仍保持锚点稳定
    if (_activePart.isHandle) {
      final resized = _resizeByHandle(originRect, globalOffset);
      _setRect(resized);
      return _rect;
    }

    return _rect;
  }

  BrushFinalizeResult end() {
    final rect = _rect;
    if (rect == null) {
      _clearGestureState();
      return const BrushFinalizeResult(rect: null, action: BrushFinalizeAction.none);
    }

    final validRect = _normalizeForFinalize(rect);
    if (validRect == null) {
      _rect = null;
      stateCallback(null);
      _clearGestureState();
      return const BrushFinalizeResult(rect: null, action: BrushFinalizeAction.none);
    }

    if (validRect != rect) {
      _rect = validRect;
      stateCallback(_rect);
    }

    final action = _creating
        ? BrushFinalizeAction.created
        : (_moveStart != null || _activePart.isHandle)
        ? BrushFinalizeAction.updated
        : BrushFinalizeAction.none;

    _clearGestureState();

    return BrushFinalizeResult(rect: _rect, action: action);
  }

  Rect? move(double x, double y, double x1, double y1) {
    final rect = Rect.fromLTRB(math.min(x, x1), math.min(y, y1), math.max(x, x1), math.max(y, y1));

    final nextRect = BrushUtil.applyBrushMode(rect, extent, mode);
    final clamped = BrushUtil.clampRectToExtent(nextRect, extent);
    final valid = _normalizeForFinalize(clamped);

    if (valid == null) {
      remove();
      return null;
    }

    _setRect(valid);
    return _rect;
  }

  void remove() {
    if (_rect == null) {
      _clearGestureState();
      return;
    }
    _rect = null;
    stateCallback(null);
    _clearGestureState();
  }

  @override
  void dispose() {
    remove();
  }

  Rect? _normalizeForFinalize(Rect rect) {
    final clamped = BrushUtil.clampRectToExtent(rect, extent);
    final normalized = BrushUtil.applyBrushMode(clamped, extent, mode);

    if (normalized.width < minWidth || normalized.height < minHeight) {
      if (mode == BrushMode.x && normalized.width >= minWidth) {
        return normalized;
      }
      if (mode == BrushMode.y && normalized.height >= minHeight) {
        return normalized;
      }
      return null;
    }
    return normalized;
  }

  void _clearGestureState() {
    _start = null;
    _moveStart = null;
    _dragOriginRect = null;
    _creating = false;
    _activePart = BrushHitPart.none;
  }

  void _setRect(Rect? next) {
    if (_rect == next) return;
    _rect = next;
    stateCallback(_rect);
  }

  Rect _resizeByHandle(Rect rect, Offset globalOffset) {
    double left = rect.left;
    double top = rect.top;
    double right = rect.right;
    double bottom = rect.bottom;

    final clampedX = globalOffset.dx.clamp(extent.left, extent.right).toDouble();
    final clampedY = globalOffset.dy.clamp(extent.top, extent.bottom).toDouble();
    switch (_activePart) {
      case BrushHitPart.top:
        top = clampedY;
        break;
      case BrushHitPart.right:
        right = clampedX;
        break;
      case BrushHitPart.bottom:
        bottom = clampedY;
        break;
      case BrushHitPart.left:
        left = clampedX;
        break;
      case BrushHitPart.topLeft:
        left = clampedX;
        top = clampedY;
        break;
      case BrushHitPart.topRight:
        right = clampedX;
        top = clampedY;
        break;
      case BrushHitPart.bottomRight:
        right = clampedX;
        bottom = clampedY;
        break;
      case BrushHitPart.bottomLeft:
        left = clampedX;
        bottom = clampedY;
        break;
      case BrushHitPart.none:
      case BrushHitPart.background:
      case BrushHitPart.selection:
        break;
    }

    final normalized = Rect.fromLTRB(math.min(left, right), math.min(top, bottom), math.max(left, right), math.max(top, bottom));

    return BrushUtil.applyBrushMode(BrushUtil.clampRectToExtent(normalized, extent), extent, mode);
  }
}

abstract class AbstractBrushInteraction extends Interaction {
  @protected
  final stateApplier = BrushStateApplier();

  final Brush brush;

  /// 获取操作范围（全局坐标系）
  final Rect Function(CoordView coord)? extentGetter;

  @protected
  CoordView? coord;
  @protected
  BrushController? controller;
  CoordView? _controllerCoord;
  bool _dragging = false;
  late final FrameCoalescer<(Context, Offset)> _updateCoalescer = FrameCoalescer(
    callback: (payload) {
      if (isDisposed || !enable || !_dragging) return;
      _applyScrollUpdate(payload.$1, payload.$2);
    },
  );

  AbstractBrushInteraction({
    required this.brush,
    this.extentGetter,
    super.enable,
    super.priority,
    super.dragBehavior = GestureDragBehavior.captureOnStart,
    super.events = const [TriggerEvent.drag, TriggerEvent.tap],
  });

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _dragging = false;
      _updateCoalescer.cancel();
      removeBrush(c: contextOrNull, emit: false, notifyEvent: false);
    }
  }

  @override
  bool hitTest(Context c, Offset globalOffset) {
    if (!enable || isDisposed) {
      return false;
    }
    if (brush.removeOnTapOutside && (controller?.hasBrush ?? false)) {
      return true;
    }
    return findTopCoord(c, globalOffset) != null;
  }

  @override
  void onTap(Context c, GestureEvent event) {
    final controller = this.controller;
    if (controller == null || !controller.hasBrush) return;
    if (!brush.removeOnTapOutside) return;

    final currentCoord = coord;
    final hit = controller.hitTest(event.position);

    if (hit.part == BrushHitPart.background || hit.part == BrushHitPart.none) {
      _removeBrushInternal(c: c, coord: currentCoord, emit: true, notifyEvent: true);
    }
  }

  @override
  void onScrollStart(Context c, GestureEvent event) {
    _updateCoalescer.cancel();
    _dragging = false;
    final hitCoord = findPrimaryCoord(c, event.position);
    if (hitCoord == null) return;

    final prevCoord = coord;
    if (prevCoord != null && !identical(prevCoord, hitCoord) && (this.controller?.hasBrush ?? false)) {
      _removeBrushInternal(c: c, coord: prevCoord, emit: false, notifyEvent: false);
    }

    coord = hitCoord;
    _dragging = true;
    final controller = ensureController(hitCoord, c);
    final hit = controller.hitTest(event.position);
    controller.start(event.position, part: hit.part);
    final rect = controller.rect;
    final e = BrushEvent(op: BrushOp.start, globalRect: rect, source: EventSource.userInput, brush: brush);
    dispatchEvent(e);
    if (rect != null) {
      dispatchAction(BrushAction(op: BrushOp.start, globalRect: rect, coord: hitCoord, brush: brush, notifyEvent: false));
    }
    didStartBrush(c, hitCoord, rect);
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    if (event.rawEvent is PointerScrollEvent) return;
    if (!_dragging || controller == null || coord == null) return;
    _updateCoalescer.call((c, event.position));
  }

  void _applyScrollUpdate(Context c, Offset position) {
    final controller = this.controller;
    final currentCoord = coord;
    if (controller == null || currentCoord == null) return;
    final rect = controller.update(position);
    if (rect == null) return;
    final e = BrushEvent(globalRect: rect, op: BrushOp.update, source: EventSource.interaction, brush: brush);
    dispatchEvent(e);
    dispatchAction(BrushAction(op: BrushOp.update, globalRect: rect, coord: currentCoord, brush: brush, notifyEvent: false));
    didUpdateBrush(c, currentCoord, rect);
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    if (!_dragging) {
      _updateCoalescer.cancel();
      return;
    }
    _updateCoalescer.flush();
    _dragging = false;
    final controller = this.controller;
    final currentCoord = coord;
    if (controller == null || currentCoord == null) return;
    final result = controller.end();
    if (result.rect == null) {
      _dispatchBrushClearAction(c, currentCoord);
      didCancelBrush(c, currentCoord);
      return;
    }

    final rect = result.rect!;
    final e = BrushEvent(
      op: BrushOp.end,
      globalRect: rect,
      source: EventSource.interaction,
      brush: brush,
    );
    dispatchEvent(e);
    dispatchAction(BrushAction(op: BrushOp.end, globalRect: rect, coord: currentCoord, brush: brush, notifyEvent: false));
    didEndBrush(c, currentCoord, rect);
  }

  @protected
  CoordView? findPrimaryCoord(Context c, Offset globalOffset) {
    return findTopCoord(c, globalOffset);
  }

  @protected
  BrushController ensureController(CoordView coord, Context context) {
    final extent = extentGetter?.call(coord) ?? coord.windowBox.shift(coord.globalOffset);
    final current = controller;
    if (current != null && identical(_controllerCoord, coord) && current.extent == extent) return current;
    current?.dispose();

    final hitTester = BrushHitTester(enabledHandles: BrushUtil.effectiveHandlesForMode(brush.mode, brush.selectedHandles));

    final created = BrushController(
      extent: extent,
      mode: brush.mode,
      hitTester: hitTester,
      minWidth: brush.minWidth,
      minHeight: brush.minHeight,
      stateCallback: (rect) {
        //   context.componentBridge.brushNotifier.notify(BrushState(rect: rect));
      },
    );
    controller = created;
    _controllerCoord = coord;
    return created;
  }

  /// 程序触发：用 selection 直接设置 brush
  void moveToSelection(Context c, Coord coord, Rect rect, {bool emit = false, bool notifyEvent = true}) {
    final coordView = c.viewManager.coordViewOf(coord);
    if (coordView == null) return;
    final prevCoord = this.coord;
    if (prevCoord != null && !identical(prevCoord, coordView) && (this.controller?.hasBrush ?? false)) {
      _removeBrushInternal(c: c, coord: prevCoord, emit: false, notifyEvent: false);
    }
    final controller = ensureController(coordView, c);
    final finalRect = controller.move(rect.left, rect.top, rect.right, rect.bottom);

    if (finalRect == null) {
      _dispatchBrushClearAction(c, coordView);
      didCancelBrush(c, coordView);
      return;
    }
    if (notifyEvent) {
      final e = BrushEvent(op: BrushOp.end, source: EventSource.interaction, globalRect: finalRect, brush: brush);
      dispatchEvent(e);
      dispatchAction(BrushAction(op: BrushOp.end, globalRect: finalRect, coord: coordView, brush: brush, notifyEvent: false));
      didEndBrush(c, coordView, finalRect);
    } else {
      dispatchAction(BrushAction(op: BrushOp.end, globalRect: finalRect, coord: coordView, brush: brush, notifyEvent: false));
      didSyncBrush(c, coordView, finalRect);
    }
    this.coord = coordView;
  }

  void removeBrush({Context? c, bool emit = false, bool notifyEvent = true}) {
    _removeBrushInternal(c: c, coord: coord, emit: emit, notifyEvent: notifyEvent);
  }

  void _removeBrushInternal({required Context? c, required CoordView? coord, required bool emit, required bool notifyEvent}) {
    _dragging = false;
    _updateCoalescer.cancel();
    final currentController = controller;
    if (currentController == null) {
      this.coord = null;
      _controllerCoord = null;
      return;
    }
    final hadBrush = currentController.hasBrush;
    currentController.remove();

    if (hadBrush) {
      final e = BrushEvent(op: BrushOp.clear, brush: brush, source: EventSource.interaction);
      if (notifyEvent) {
        dispatchEvent(e);
      }
      if (c != null && coord != null) {
        _dispatchBrushClearAction(c, coord);
      }
      didRemoveBrush(c, coord, emit);
    }
    this.coord = null;
    _controllerCoord = null;
  }

  void _dispatchBrushClearAction(Context c, CoordView coord) {
    dispatchAction(BrushAction(op: BrushOp.clear, globalRect: Rect.zero, coord: coord, brush: brush, notifyEvent: false));
  }

  @override
  void onDetach(Context context) {
    _dragging = false;
    _updateCoalescer.cancel();
    final currentCoord = coord;
    final hadBrush = controller?.hasBrush ?? false;
    if (hadBrush) {
      willDisposeBrush(currentCoord);
    }
    controller?.dispose();
    controller = null;
    coord = null;
    _controllerCoord = null;
    super.onDetach(context);
  }

  /// Hooks
  @protected
  void didStartBrush(Context c, CoordView coord, Rect? rect) {}

  @protected
  void didUpdateBrush(Context c, CoordView coord, Rect rect) {}

  @protected
  void didEndBrush(Context c, CoordView coord, Rect rect) {}

  /// 程序同步但不派发事件时用
  @protected
  void didSyncBrush(Context c, CoordView coord, Rect rect) {}

  /// end() 后 rect 无效或尺寸太小
  @protected
  void didCancelBrush(Context c, CoordView coord) {}

  @protected
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {}

  @protected
  void willDisposeBrush(CoordView? coord) {}
}
