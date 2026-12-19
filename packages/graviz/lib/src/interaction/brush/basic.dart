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

  BrushController({
    required this.stateCallback,
    required this.extent,
    required this.mode,
    required this.hitTester,
    this.minWidth = 2,
    this.minHeight = 2,
  });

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

      final nextRect = BrushUtil.applyBrushMode(
        BrushUtil.normalizeBrushRect(globalOffset, globalOffset, extent),
        extent,
        mode,
      );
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
    final rect = BrushUtil.normalizeRect(Rect.fromLTRB(x, y, x1, y1));
    final valid = _normalizeForFinalize(rect);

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

    final normalized = BrushUtil.normalizeRect(Rect.fromLTRB(left, top, right, bottom));
    return BrushUtil.applyBrushMode(BrushUtil.clampRectToExtent(normalized, extent), extent, mode);
  }
}

/// 仅接收选区结果，不修改图元状态或过滤数据。
class BrushInteraction extends AbstractBrushInteraction {
  BrushInteraction({
    super.brush = const Brush(),
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.enable,
    super.events,
  });
}

abstract class AbstractBrushInteraction extends Interaction {
  final void Function(BrushSelection selection)? onBrushStart;
  final void Function(BrushSelection selection)? onBrushUpdate;
  final void Function(BrushSelection selection)? onBrushEnd;
  final VoidCallback? onBrushRemove;

  final Brush brush;

  /// 获取操作范围（全局坐标系）
  final Rect Function(CoordView coord)? extentGetter;
  @protected
  final stateApplier = const BrushStateApplier();

  @protected
  CoordView? coord;

  @protected
  BrushController? controller;

  CoordView? _controllerCoord;
  BrushMode? _controllerMode;
  bool _dragging = false;

  late final _updateCoalescer = createFrameCoalescer<(Context, Offset)>(
    callback: (payload) {
      if (!_dragging) return;
      _applyScrollUpdate(payload.$1, payload.$2);
    },
  );

  AbstractBrushInteraction({
    required this.brush,
    this.onBrushStart,
    this.onBrushUpdate,
    this.onBrushEnd,
    this.onBrushRemove,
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
    return hasHitTarget(c, globalOffset);
  }

  @protected
  bool hasHitTarget(Context c, Offset globalOffset) => findTopCoord(c, globalOffset) != null;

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

    _clearIfSwitchingCoord(c, hitCoord);

    coord = hitCoord;
    _dragging = true;
    final controller = ensureController(hitCoord, c);
    final hit = controller.hitTest(event.position);
    controller.start(event.position, part: hit.part);
    final rect = controller.rect;
    _emitBrushState(op: BrushOp.start, coord: hitCoord, rect: rect, source: EventSource.userInput);
    didStartBrush(c, hitCoord, rect);
    if (rect != null) onBrushStart?.call(selectionOf(c, hitCoord, rect));
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    if (event.isScrollWheel) return;
    if (!_dragging || controller == null || coord == null) return;
    _updateCoalescer.call((c, event.position));
  }

  void _applyScrollUpdate(Context c, Offset position) {
    final controller = this.controller;
    final currentCoord = coord;
    if (controller == null || currentCoord == null) return;
    final rect = controller.update(position);
    if (rect == null) return;
    _emitBrushState(op: BrushOp.update, coord: currentCoord, rect: rect);
    final selection = onBrushUpdate == null ? null : selectionOf(c, currentCoord, rect);
    didUpdateBrush(c, currentCoord, rect);
    if (selection != null) onBrushUpdate!(selection);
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
    _emitBrushState(op: BrushOp.end, coord: currentCoord, rect: rect);
    _end(c, currentCoord, rect);
  }

  @protected
  CoordView? findPrimaryCoord(Context c, Offset globalOffset) {
    return findTopCoord(c, globalOffset);
  }

  @protected
  BrushMode resolveBrushMode(CoordView coord) => brush.mode;

  @protected
  Rect resolveExtent(CoordView coord) => extentGetter?.call(coord) ?? InteractionUtil.plotGlobalRect(coord);

  @protected
  void onBeforeRecreateController(Context context, CoordView? previousCoord, BrushController current) {}

  @protected
  BrushController ensureController(CoordView coord, Context context) {
    final mode = resolveBrushMode(coord);
    final extent = resolveExtent(coord);
    final current = controller;
    if (current != null && identical(_controllerCoord, coord) && _controllerMode == mode && current.extent == extent) {
      return current;
    }
    if (current != null) {
      onBeforeRecreateController(context, _controllerCoord ?? this.coord, current);
      current.dispose();
    }

    final hitTester = BrushHitTester(
      enabledHandles: BrushUtil.effectiveHandlesForMode(mode, brush.selectedHandles),
    );

    final created = BrushController(
      extent: extent,
      mode: mode,
      hitTester: hitTester,
      minWidth: brush.minWidth,
      minHeight: brush.minHeight,
      stateCallback: (_) {},
    );
    controller = created;
    _controllerCoord = coord;
    _controllerMode = mode;
    return created;
  }

  /// 程序触发：用 selection 直接设置 brush
  void moveToSelection(Context c, Coord coord, Rect rect, {bool emit = false, bool notifyEvent = true}) {
    final coordView = c.viewManager.coordViewOf(coord);
    if (coordView == null) return;
    _clearIfSwitchingCoord(c, coordView);
    final controller = ensureController(coordView, c);
    // 回调可能立即移除选框，需要在回调前绑定当前视图。
    this.coord = coordView;
    final finalRect = controller.move(rect.left, rect.top, rect.right, rect.bottom);

    if (finalRect == null) {
      _dispatchBrushClearAction(c, coordView);
      didCancelBrush(c, coordView);
      return;
    }
    _emitBrushState(op: BrushOp.end, coord: coordView, rect: finalRect, emitEvent: notifyEvent);
    if (notifyEvent) {
      _end(c, coordView, finalRect);
    } else {
      didSyncBrush(c, coordView, finalRect);
    }
  }

  void _clearIfSwitchingCoord(Context c, CoordView targetCoord) {
    final prevCoord = coord;
    if (prevCoord != null && !identical(prevCoord, targetCoord) && (controller?.hasBrush ?? false)) {
      _removeBrushInternal(c: c, coord: prevCoord, emit: false, notifyEvent: false);
    }
  }

  void _emitBrushState({
    required BrushOp op,
    required CoordView coord,
    required Rect? rect,
    EventSource source = EventSource.interaction,
    bool emitEvent = true,
  }) {
    if (emitEvent) {
      dispatchEvent(BrushEvent(op: op, globalRect: rect, source: source, brush: brush));
    }
    if (rect != null) {
      dispatchAction(BrushAction(op: op, globalRect: rect, coord: coord, brush: brush, notifyEvent: false));
    }
  }

  void removeBrush({Context? c, bool emit = false, bool notifyEvent = true}) {
    _removeBrushInternal(c: c ?? contextOrNull, coord: coord, emit: emit, notifyEvent: notifyEvent);
  }

  void _removeBrushInternal({
    required Context? c,
    required CoordView? coord,
    required bool emit,
    required bool notifyEvent,
  }) {
    _dragging = false;
    _updateCoalescer.cancel();
    final currentController = controller;
    if (currentController == null) {
      this.coord = null;
      _controllerCoord = null;
      _controllerMode = null;
      return;
    }
    final hadBrush = currentController.hasBrush;
    currentController.remove();

    if (hadBrush) {
      if (notifyEvent) {
        dispatchEvent(BrushEvent(op: BrushOp.clear, brush: brush, source: EventSource.interaction));
      }
      if (c != null && coord != null) {
        _dispatchBrushClearAction(c, coord);
      }
      didRemoveBrush(c, coord, emit);
    }
    this.coord = null;
    _controllerCoord = null;
    _controllerMode = null;
    if (hadBrush && notifyEvent) onBrushRemove?.call();
  }

  void _end(Context c, CoordView view, Rect rect) {
    // 在过滤或缩放改变布局前取快照，回调可直接移除已完成的选区。
    final selection = onBrushEnd == null ? null : selectionOf(c, view, rect);
    didEndBrush(c, view, rect);
    if (selection != null) onBrushEnd!(selection);
  }

  @protected
  bool matchesRect(Rect element, Rect selection) => BrushUtil.matchesRect(element, selection, brush.strategy);

  /// 图元命中的范围，可与回调返回的原始选区区分。
  @protected
  Rect hitRectOf(Rect selection) => selection;

  @protected
  BrushSelection selectionOf(Context c, CoordView view, Rect rect) {
    const mapper = BrushSelectionMapper();
    final mode = controller?.mode ?? brush.mode;
    // 坐标轴热区可能位于绘图区外，按视觉方向扩展回绘图区。
    final plot = InteractionUtil.plotGlobalRect(view);
    final area = BrushUtil.applyBrushMode(rect, plot, mode);
    final hitArea = hitRectOf(area);
    final normalized = mapper.selectionOf(c, view, area);
    final domains = <Mark, DomainRangeSelection>{};
    final hits = <LeafElement>[];
    final ranges = <(Mark, AxisDim), (Object?, Object?)>{};
    for (final layer in markViewsOfCoord(view)) {
      final selection = mapper.selectionOf(c, view, area, view: layer);
      domains[layer.mark] = selection;
      for (final axis in const [AxisDim.x, AxisDim.y]) {
        final scale = c.scaleOf(layer.mark, axis.isX ? Dim.x : Dim.y);
        final range = axis.isX ? selection.domainX : selection.domainY;
        final start = range.minValue.value;
        final end = range.maxValue.value;
        if (scale is ContinuousScale<dynamic, num>) {
          ranges[(layer.mark, axis)] = (scale.invert(start), scale.invert(end));
        } else if (scale is BandScale) {
          final bands = ScaleAdapter.bandsOf(scale, start, end);
          if (bands.isNotEmpty) {
            final last = bands.last.index + (scale.axisMode == BandMode.bb ? 1 : 0);
            ranges[(layer.mark, axis)] = (scale.domain[bands.first.index], scale.domain[last]);
          }
        }
      }
      if (area.isEmpty) continue;
      final local = InteractionUtil.globalRectToLocal(layer, hitArea);
      for (final element in layer.getAllElements()) {
        if (element is! MarkElement || element.removed) continue;
        if (element is LeafElement) {
          final box = element.boundary.asRect;
          if (!box.isEmpty && matchesRect(box, local)) hits.add(element);
        } else if (element is ElementGroup) {
          for (final leaf in element.elementList) {
            if (leaf.removed) continue;
            final point = InteractionUtil.leafCenterGlobal(layer, leaf);
            if (point != null && hitArea.contains(point)) hits.add(leaf);
          }
        }
      }
    }
    return BrushSelection(
      coord: view,
      globalRect: rect,
      localRect: InteractionUtil.globalRectToPlotLocal(view, rect),
      mode: mode,
      domainX: normalized.domainX,
      domainY: normalized.domainY,
      elements: List.unmodifiable(hits),
      datums: List.unmodifiable(hits.map((e) => e.datum)),
      domains: Map.unmodifiable(domains),
      ranges: Map.unmodifiable(ranges),
    );
  }

  void _dispatchBrushClearAction(Context c, CoordView coord) {
    dispatchAction(
      BrushAction(op: BrushOp.clear, globalRect: Rect.zero, coord: coord, brush: brush, notifyEvent: false),
    );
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
    _controllerMode = null;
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
