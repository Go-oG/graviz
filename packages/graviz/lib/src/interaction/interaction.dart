import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Element;
import 'package:graviz/graviz.dart';

enum TriggerEvent { keyDown, keyUp, keyRepeat, point, hover, tap, doubleTap, longPress, drag, zoom }

abstract class Interaction extends GestureNode with DisposerMixin {
  final List<TriggerEvent> events;
  bool _enable;
  Context? _context;
  List<Disposable> _attachmentResources = [];
  final List<RateLimiter<dynamic>> _rateLimiters = [];

  Interaction({
    required this.events,
    bool enable = true,
    super.priority = Priority.normal,
    super.dragBehavior = GestureDragBehavior.discardOnLeave,
  }) : _enable = enable;

  bool get enable => _enable;

  set enable(bool value) {
    if (_enable == value) {
      return;
    }
    _enable = value;
    final c = _context;
    if (c == null || isDisposed) {
      return;
    }
    if (value) {
      c.gestureDispatcher.addGestureNode(this);
    } else {
      _cancelRateLimiters();
      c.gestureDispatcher.removeGestureNode(this);
    }
    onEnableChanged(value);
  }

  @protected
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      onDeactivate(_context);
    }
  }

  /// 在交互被禁用或从图表卸载时统一触发的清理钩子。
  /// 若子类只需在禁用与卸载时执行相同清理逻辑，直接覆写此方法即可。
  @protected
  void onDeactivate(Context? context) {}

  /// 在画布上方使用同一局部坐标系绘制交互反馈
  /// 首次构建可能早于 [init]，请直接使用传入的 [option] 和 [controller]
  OverlayWidget? buildOverlay(ChartOption option, ChartController controller) => null;

  @nonVirtual
  void init(Context context) {
    if (isDisposed || identical(_context, context)) return;
    if (_context != null) {
      throw StateError('Detach the interaction from its current chart before attaching it to another chart.');
    }
    _context = context;
    try {
      onInit(context);
    } catch (_) {
      detach(context);
      rethrow;
    }
  }

  @override
  void addDispose(Disposable dispose) {
    if (isDisposed) {
      dispose.dispose();
      return;
    }
    _attachmentResources.add(dispose);
  }

  @protected
  void onInit(Context context) {
    final dispatcher = context.gestureDispatcher;
    for (final e in events) {
      switch (e) {
        case TriggerEvent.point:
          _bindPoint();
          break;
        case TriggerEvent.hover:
          _bindHover();
          break;
        case TriggerEvent.tap:
          _bindTap();
          break;
        case TriggerEvent.doubleTap:
          _bindDoubleTap();
          break;
        case TriggerEvent.longPress:
          _bindLongPress();
          break;
        case TriggerEvent.drag:
          _bindScroll();
          break;
        case TriggerEvent.zoom:
          _bindZoom();
          break;
        case TriggerEvent.keyDown:
          registerKeyDown(onKeyDown);
          break;
        case TriggerEvent.keyUp:
          registerKeyUp(onKeyUp);
          break;
        case TriggerEvent.keyRepeat:
          registerKeyRepeat(onKeyRepeat);
          break;
      }
    }
    if (_enable) {
      dispatcher.addGestureNode(this);
    }
  }

  /// Removes the binding to this chart so the interaction can be attached again.
  @nonVirtual
  void detach(Context context) {
    if (!identical(_context, context)) return;
    _cancelRateLimiters();
    context.gestureDispatcher.removeGestureNode(this);
    clearGestureListener();
    try {
      onDetach(context);
    } finally {
      _context = null;
      _releaseAttachmentResources();
    }
  }

  /// Cancels pending work and clears state associated with the departing chart.
  @protected
  @mustCallSuper
  void onDetach(Context context) {
    onDeactivate(context);
  }

  void _cancelRateLimiters() {
    for (final limiter in _rateLimiters) {
      limiter.cancel();
    }
  }

  void _disposeRateLimiters() {
    if (_rateLimiters.isEmpty) return;
    for (final limiter in _rateLimiters) {
      limiter.dispose();
    }
    _rateLimiters.clear();
  }

  @protected
  FrameCoalescer<T> createFrameCoalescer<T>({
    required void Function(T value) callback,
    T Function(T previous, T next)? merge,
    bool leading = true,
  }) {
    final coalescer = FrameCoalescer<T>(
      leading: leading,
      merge: merge,
      callback: (value) {
        if (isDisposed || !enable) return;
        callback(value);
      },
    );
    _rateLimiters.add(coalescer);
    return coalescer;
  }

  @protected
  Debouncer<T> createDebouncer<T>({
    Duration wait = const Duration(milliseconds: 120),
    bool leading = true,
    bool trailing = true,
    required void Function(T value) callback,
  }) {
    final debouncer = Debouncer<T>(
      wait: wait,
      leading: leading,
      trailing: trailing,
      callback: (value) {
        if (isDisposed || !enable) return;
        callback(value);
      },
    );
    _rateLimiters.add(debouncer);
    return debouncer;
  }

  @protected
  Throttler<T> createThrottler<T>({
    Duration wait = const Duration(milliseconds: 16),
    bool leading = true,
    bool trailing = true,
    required void Function(T value) callback,
  }) {
    final throttler = Throttler<T>(
      wait: wait,
      leading: leading,
      trailing: trailing,
      callback: (value) {
        if (isDisposed || !enable) return;
        callback(value);
      },
    );
    _rateLimiters.add(throttler);
    return throttler;
  }

  @protected
  void listenEvent<T extends ChartEvent>(
    Context context,
    void Function(T event) handler, {
    bool guardEnabled = true,
  }) {
    addDispose(
      context.eventDispatcher.listener<T>((event) {
        if (isDisposed || (guardEnabled && !enable)) return;
        handler(event);
      }),
    );
  }

  /// 监听 [LifecycleType.afterRender] 并在本帧渲染后的 postFrameCallback 中执行 [callback]，
  /// 自动处理防重入合并、上下文一致性与销毁守卫。
  @protected
  void listenAfterRender(
    Context context,
    VoidCallback callback, {
    VoidCallback? onAfterLayout,
    bool Function()? shouldSchedule,
  }) {
    var scheduled = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (event.type == LifecycleType.afterLayout) {
          onAfterLayout?.call();
          return;
        }
        if (event.type != LifecycleType.afterRender || !enable || isDisposed || scheduled) {
          return;
        }
        if (shouldSchedule != null && !shouldSchedule()) {
          return;
        }
        scheduled = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          scheduled = false;
          if (isDisposed || !enable || !identical(_context, context) || context.isDisposed) {
            return;
          }
          callback();
        });
      }),
    );
  }

  void _releaseAttachmentResources() {
    if (_attachmentResources.isEmpty) return;
    final resources = _attachmentResources;
    _attachmentResources = [];
    disposeList(resources);
  }

  @override
  void dispose() {
    if (isDisposed) return;
    try {
      final current = _context;
      if (current == null) {
        _releaseAttachmentResources();
      } else {
        detach(current);
      }
    } finally {
      _disposeRateLimiters();
      super.dispose();
    }
  }

  @protected
  Context get context => _context!;

  @protected
  Context? get contextOrNull => _context;

  @protected
  bool get hasContext => _context != null;

  @protected
  List<Element> searchElements(Context c, Offset globalOffset) {
    final list = <Element>[];
    for (final view in c.viewManager.markViewMap.values) {
      if (!view.isInteractive || !view.hasSize || !view.globalBox.contains(globalOffset)) {
        continue;
      }
      list.addAll(view.getAllElements());
    }
    return list;
  }

  @protected
  List<Element> searchAllElements(Context c) {
    final list = <Element>[];
    for (final view in c.viewManager.markViewMap.values) {
      if (!view.isInteractive || !view.hasSize) {
        continue;
      }
      list.addAll(view.getAllElements());
    }
    return list;
  }

  @protected
  Map<MarkView, List<Element>>? searchElementsOfMap(Context c, Offset eventPosition) {
    if (c.viewManager.rootView == null) {
      return null;
    }
    final result = <MarkView, List<Element>>{};
    for (final view in c.viewManager.markViewMap.values) {
      if (!view.isInteractive || !view.hasSize || !view.globalBox.contains(eventPosition)) {
        continue;
      }
      final local = view.globalToLocal(eventPosition, includeScroll: true);
      final hitList = view.hitTestElements(local);
      if (hitList.isNotEmpty) {
        result[view] = hitList;
      }
    }
    return result;
  }

  @protected
  List<MarkView> searchMarkViews(Context c, Offset globalOffset) {
    final list = <MarkView>[];
    List<MarkView>? edgeViews;
    for (final view in c.viewManager.markViewMap.values) {
      if (!view.isInteractive || !view.hasSize) continue;
      final box = view.globalBox;
      if (box.contains(globalOffset)) {
        list.add(view);
      } else if (list.isEmpty && globalOffset >= box.topLeft && globalOffset <= box.bottomRight) {
        // 数据极值可能正好落在右边或下边。相邻视图共边时仍优先使用包含该点的半开矩形。
        (edgeViews ??= []).add(view);
      }
    }
    return list.isNotEmpty ? list : edgeViews ?? list;
  }

  @protected
  List<MarkView> searchAllMarkViews(Context c) =>
      c.viewManager.markViewMap.values.where((view) => view.isInteractive && view.hasSize).toList();

  @protected
  List<Element> getCoordAllElements(CoordView view) {
    final resultList = <Element>[];
    for (final markView in view.markViews) {
      if (!markView.isInteractive || !markView.hasSize) {
        continue;
      }
      resultList.addAll(markView.getAllElements());
    }
    return resultList;
  }

  bool _coordContains(CoordView coord, Offset globalOffset, bool useContainerBox) {
    if (!coord.isInteractive || !coord.hasSize) {
      return false;
    }
    if (!useContainerBox) {
      return coord.globalBox.contains(globalOffset);
    }
    return coord.windowBox.contains(globalOffset - coord.globalOffset);
  }

  @protected
  CoordView? findFirstCoord(Context c, Offset globalOffset, {bool useContainerBox = true}) {
    final coords = c.viewManager.coordViews;
    for (var i = 0; i < coords.length; i++) {
      final coord = coords[i];
      if (_coordContains(coord, globalOffset, useContainerBox)) {
        return coord;
      }
    }
    return null;
  }

  @protected
  CoordView? findTopCoord(Context c, Offset globalOffset, {bool useContainerBox = true}) {
    final coords = c.viewManager.coordViews;
    for (var i = coords.length - 1; i >= 0; i--) {
      final coord = coords[i];
      if (_coordContains(coord, globalOffset, useContainerBox)) {
        return coord;
      }
    }
    return null;
  }

  @protected
  List<CoordView> searchCoords(Context c, Offset globalOffset, {bool useContainerBox = true}) {
    final result = <CoordView>[];
    final coords = c.viewManager.coordViews;
    for (var i = 0; i < coords.length; i++) {
      final coord = coords[i];
      if (_coordContains(coord, globalOffset, useContainerBox)) {
        result.add(coord);
      }
    }
    return result;
  }

  @protected
  void repaintDirty(MarkView view, List<Rect> dirty) {
    if (dirty.isEmpty) {
      return;
    }
    view.repaint(dirty: dirty);
  }

  @protected
  Iterable<MarkView> markViewsOfCoord(CoordView coord) =>
      coord.markViews.where((view) => view.isInteractive && view.hasSize);

  @override
  bool hitTest(Context c, Offset globalOffset) {
    /// 默认直接返回启用状态，后续是否继续处理由子类处理，避免多次查找
    return _enable && !isDisposed;
  }

  @protected
  void dispatchEvent(ChartEvent event) => _context?.dispatchEvent(event);

  @protected
  void dispatchAction(ChartAction? action) {
    final c = _context;
    if (action == null || c == null || c.actionDispatcher.isDisposed) {
      return;
    }
    c.dispatchAction(c, action);
  }

  void _bindPoint() => registerPoint(onPoint);

  void _bindTap() => registerTap(onTap);

  void _bindDoubleTap() => registerDoubleTap(onDoubleTap);

  void _bindLongPress() => registerLongPress(onLongPressStart, onLongPressUpdate, onLongPressEnd);

  void _bindHover() => registerHover(onHoverStart, onHoverUpdate, onHoverEnd);

  void _bindScroll() => registerScroll(onScrollStart, onScrollUpdate, onScrollEnd);

  void _bindZoom() => registerZoom(onZoomStart, onZoomUpdate, onZoomEnd);

  KeyEventResult onKeyDown(Context c, KeyDownEvent event) {
    return KeyEventResult.ignored;
  }

  KeyEventResult onKeyUp(Context c, KeyUpEvent event) {
    return KeyEventResult.ignored;
  }

  KeyEventResult onKeyRepeat(Context c, KeyRepeatEvent event) {
    return KeyEventResult.ignored;
  }

  /// ======== 手势回调 ===============
  @protected
  void onPoint(Context c, PointerEvent event) {}

  @protected
  void onTap(Context c, GestureEvent event) {}

  @protected
  void onDoubleTap(Context c, GestureEvent event) {}

  @protected
  void onHoverStart(Context c, GestureEvent event) {}

  @protected
  void onHoverUpdate(Context c, GestureEvent event) {}

  @protected
  void onHoverEnd(Context c, GestureEvent event) {}

  @protected
  void onLongPressStart(Context c, GestureEvent event) {}

  @protected
  void onLongPressUpdate(Context c, GestureEvent event) {}

  @protected
  void onLongPressEnd(Context c) {}

  @protected
  void onScrollStart(Context c, GestureEvent event) {}

  @protected
  void onScrollUpdate(Context c, GestureEvent event) {}

  @protected
  void onScrollEnd(Context c, GestureEvent event) {}

  @protected
  void onZoomStart(Context c, GestureEvent event) {}

  @protected
  void onZoomUpdate(Context c, GestureEvent event) {}

  @protected
  void onZoomEnd(Context c) {}
}

class OverlayWidget {
  final Widget widget;

  final Priority level;

  OverlayWidget({required this.widget, this.level = Priority.normal});
}
