import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';

/// ============== 手势识别状态机 =======================
@internal
class GestureHandler implements Disposable {
  final GestureDispatcher dispatcher;
  final GestureConfig config;

  GestureHandler(this.dispatcher) : config = dispatcher.config;

  /// =========== 运行中数据 =====
  final List<GTouch> touches = <GTouch>[];
  double initScaleDistance = 1.0;
  GState state = GState.unknown;

  Timer? doubleTapTimer;
  Timer? longPressTimer;

  Context? _pendingTapContext;
  PointerEvent? _pendingTapEvent;
  Offset? _pendingTapPos;

  int? _panZoomPointer;
  bool _panZoomZooming = false;
  bool _panZoomScrolling = false;

  @override
  void dispose() {
    cleanupTimer();
    state = GState.unknown;
    initScaleDistance = 1.0;
    touches.clear();
    _resetPanZoomState();
  }

  void _resetPanZoomState() {
    _panZoomPointer = null;
    _panZoomZooming = false;
    _panZoomScrolling = false;
  }

  void onPointerSignal(Context c, PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      if (config.enableScroll) {
        dispatcher.onScrollSignal(c, event);
      }
      return;
    }
    if (event is PointerScaleEvent) {
      if (config.enableZoom && event.scale.isFinite && event.scale > 0 && event.scale != 1.0) {
        dispatcher.onZoomStart(c, event, event.localPosition);
        dispatcher.onZoomUpdate(c, event, event.localPosition, event.scale, 0.0);
        dispatcher.onZoomEnd(c);
      }
    }
  }

  void onPointerPanZoomStart(Context c, PointerPanZoomStartEvent event) {
    _endActiveGestureBeforeTransition(c, event);
    _flushPendingTap();
    cleanupLongPressTimer();
    _panZoomPointer = event.pointer;
    _panZoomZooming = false;
    _panZoomScrolling = false;
    state = GState.panZoom;
  }

  void onPointerPanZoomUpdate(Context c, PointerPanZoomUpdateEvent event) {
    if (state != GState.panZoom || _panZoomPointer != event.pointer) {
      return;
    }
    final isScaleOrRotate = event.scale != 1.0 || event.rotation != 0.0;
    if (config.enableZoom && (_panZoomZooming || isScaleOrRotate)) {
      if (_panZoomScrolling) {
        _panZoomScrolling = false;
        dispatcher.onScrollEnd(c, event, Velocity.zero);
      }
      if (!_panZoomZooming) {
        _panZoomZooming = true;
        dispatcher.onZoomStart(c, event, event.localPosition);
      }
      final scale = event.scale.isFinite && event.scale > 0 ? event.scale : 1.0;
      dispatcher.onZoomUpdate(c, event, event.localPosition, scale, event.rotation);
      return;
    }
    if (config.enableScroll && event.localPanDelta != Offset.zero) {
      if (!_panZoomScrolling) {
        _panZoomScrolling = true;
        dispatcher.onScrollStart(c, event);
      }
      dispatcher.onScrollUpdateWithDelta(c, event, event.localPanDelta);
    }
  }

  void onPointerPanZoomEnd(Context c, PointerPanZoomEndEvent event) {
    if (state != GState.panZoom || _panZoomPointer != event.pointer) {
      return;
    }
    final wasZooming = _panZoomZooming;
    final wasScrolling = _panZoomScrolling;
    _resetPanZoomState();
    state = GState.unknown;
    if (wasZooming) {
      dispatcher.onZoomEnd(c);
    }
    if (wasScrolling) {
      dispatcher.onScrollEnd(c, event, Velocity.zero);
    }
  }

  void onPointerDown(Context c, PointerDownEvent event) {
    if (config.onlyPrimaryButton && event.buttons != 0 && (event.buttons & kPrimaryButton) == 0) {
      return;
    }
    // 防止相同 pointer ID 重复入表（如窗口失焦漏 cancel）
    _removeTouch(event.pointer);
    final touch = GTouch(event.pointer, event.kind, event.localPosition, event);
    touches.add(touch);

    if (touchCount == 1) {
      if (config.enableScroll) {
        touch.addVelocityPosition(event.timeStamp, event.position);
      }
      state = GState.pointerDown;
      startLongPressTimer(c, touch);
      return;
    }

    // 进入多指时先干净收尾当前单指或缩放手势，避免节点停留在活跃态
    _flushPendingTap();
    cleanupLongPressTimer();
    _endActiveGestureBeforeTransition(c, event);

    if (touchCount == 2 && config.enableZoom) {
      state = GState.zoomStart;
    } else {
      state = GState.unknown;
    }
  }

  void initScaleAndRotate() {
    if (touches.length < 2) {
      initScaleDistance = 1.0;
      return;
    }
    initScaleDistance = (touches[0].currentOffset - touches[1].currentOffset).distance;
  }

  void onPointerMove(Context c, PointerMoveEvent event) {
    final touch = _touchOf(event.pointer);
    if (touch == null) {
      return;
    }
    touch.currentOffset = event.localPosition;
    touch.latestEvent = event;

    if (config.enableScroll && touchCount == 1 && (state == GState.pointerDown || state == GState.moveStart)) {
      touch.addVelocityPosition(event.timeStamp, event.position);
    }

    switch (state) {
      case GState.longPress:
        if (config.bypassScrollEventAfterLongPress) {
          dispatcher.onLongPressUpdate(c, event);
        } else {
          dispatcher.onLongPressEnd(c);
          if (config.enableScroll) {
            touch.resetVelocityTracker();
            touch.addVelocityPosition(event.timeStamp, event.position);
            switch2MoveStartState(c, touch, event);
          } else {
            state = GState.unknown;
          }
        }
        return;

      case GState.pointerDown:
        final distSq = (touch.currentOffset - touch.startOffset).distanceSquared;
        if (config.enableLongPress && distSq >= config.longPressMaxDistanceSquared) {
          cleanupLongPressTimer();
        }
        if (distSq > config.dragSlopSquared) {
          touch.exceededTapSlop = true;
          _flushPendingTap();
          if (config.enableScroll) {
            switch2MoveStartState(c, touch, event);
          }
        }
        return;

      case GState.moveStart:
        if (config.enableScroll) {
          dispatcher.onScrollUpdate(c, event);
        }
        return;

      case GState.zoomStart:
        if (!config.enableZoom || touches.length < 2) {
          state = GState.unknown;
          return;
        }
        // 双指同时对齐起始基准点，避免另一指残留旧 startOffset 导致初始旋转角跳变
        touches[0].startOffset = touches[0].currentOffset;
        touches[1].startOffset = touches[1].currentOffset;
        initScaleAndRotate();
        state = GState.zooming;
        final centerOffset = (touches[0].currentOffset + touches[1].currentOffset) * 0.5;
        dispatcher.onZoomStart(c, event, centerOffset);
        return;

      case GState.zooming:
        if (!config.enableZoom || touches.length < 2) {
          state = GState.unknown;
          dispatcher.onZoomEnd(c);
          return;
        }
        final rotation = angleBetweenLines(touches[0], touches[1]);
        final newDistance = (touches[0].currentOffset - touches[1].currentOffset).distance;
        final centerOffset = (touches[0].currentOffset + touches[1].currentOffset) * 0.5;
        final scale = initScaleDistance > 1e-6 ? newDistance / initScaleDistance : 1.0;
        dispatcher.onZoomUpdate(c, event, centerOffset, scale, rotation);
        return;

      case GState.panZoom:
      case GState.unknown:
        touch.startOffset = touch.currentOffset;
        return;
    }
  }

  void switch2MoveStartState(Context c, GTouch touch, PointerMoveEvent event) {
    state = GState.moveStart;
    touch.startOffset = event.localPosition;
    cleanupLongPressTimer();
    if (config.enableScroll) {
      dispatcher.onScrollStart(c, event);
    }
  }

  double angleBetweenLines(GTouch f, GTouch s) {
    final startAngle = math.atan2(
      f.startOffset.dy - s.startOffset.dy,
      f.startOffset.dx - s.startOffset.dx,
    );
    final currentAngle = math.atan2(
      f.currentOffset.dy - s.currentOffset.dy,
      f.currentOffset.dx - s.currentOffset.dx,
    );
    var delta = currentAngle - startAngle;
    if (delta > math.pi) {
      delta -= 2 * math.pi;
    } else if (delta <= -math.pi) {
      delta += 2 * math.pi;
    }
    return delta;
  }

  void onPointerUp(Context c, PointerEvent event) {
    final removed = _removeTouch(event.pointer);
    if (removed == null) {
      return;
    }

    switch (state) {
      case GState.pointerDown:
        cleanupLongPressTimer();
        state = GState.unknown;
        if (removed.exceededTapSlop) {
          _flushPendingTap();
          return;
        }
        _handleTapUp(c, event);
        return;

      case GState.zoomStart:
        state = GState.unknown;
        return;

      case GState.zooming:
        state = GState.unknown;
        dispatcher.onZoomEnd(c);
        return;

      case GState.moveStart:
        state = GState.unknown;
        if (config.enableScroll) {
          final speed = removed.getVelocity();
          dispatcher.onScrollEnd(c, event, speed);
        }
        return;

      case GState.longPress:
        state = GState.unknown;
        dispatcher.onLongPressEnd(c);
        return;

      case GState.panZoom:
      case GState.unknown:
        if (config.enableZoom && touchCount == 2) {
          state = GState.zoomStart;
        } else {
          state = GState.unknown;
        }
        return;
    }
  }

  void onPointerCancel(Context c, PointerCancelEvent event) {
    final removed = _removeTouch(event.pointer);
    if (removed == null) {
      return;
    }
    final prevState = state;
    cleanupLongPressTimer();
    _flushPendingTap();
    state = GState.unknown;

    if (prevState == GState.zooming) {
      dispatcher.onZoomEnd(c);
    } else if (prevState == GState.moveStart && config.enableScroll) {
      dispatcher.onScrollCancel(c, event);
    } else if (prevState == GState.longPress) {
      dispatcher.onLongPressEnd(c);
    }
  }

  void _endActiveGestureBeforeTransition(Context c, PointerEvent event) {
    switch (state) {
      case GState.moveStart:
        if (config.enableScroll) {
          dispatcher.onScrollEnd(c, event, Velocity.zero);
        }
        return;
      case GState.longPress:
        dispatcher.onLongPressEnd(c);
        return;
      case GState.zooming:
        dispatcher.onZoomEnd(c);
        return;
      case GState.panZoom:
        final wasZooming = _panZoomZooming;
        final wasScrolling = _panZoomScrolling;
        _resetPanZoomState();
        if (wasZooming) {
          dispatcher.onZoomEnd(c);
        }
        if (wasScrolling) {
          dispatcher.onScrollEnd(c, event, Velocity.zero);
        }
        return;
      case GState.pointerDown:
      case GState.zoomStart:
      case GState.unknown:
        return;
    }
  }

  void _handleTapUp(Context c, PointerEvent event) {
    if (!config.enableDoubleTap) {
      callOnTap(c, event);
      return;
    }

    if (doubleTapTimer == null) {
      if (!config.ignoreTapOnDoubleTap) {
        callOnTap(c, event);
      }
      startDoubleTapTimer(c, event);
      return;
    }

    final prevPos = _pendingTapPos;
    final withinSlop =
        prevPos != null && (event.localPosition - prevPos).distanceSquared <= config.doubleTapSlopSquared;
    if (withinSlop) {
      cleanupDoubleTimer();
      if (!config.ignoreTapOnDoubleTap) {
        callOnTap(c, event);
      }
      dispatcher.onDoubleTap(c, event);
    } else {
      // 两次点击距离超出双击范围：先补发被延迟的前一次单击，再以本次点击开启新窗口
      _flushPendingTap();
      if (!config.ignoreTapOnDoubleTap) {
        callOnTap(c, event);
      }
      startDoubleTapTimer(c, event);
    }
  }

  void startLongPressTimer(Context c, GTouch touch) {
    if (!config.enableLongPress) {
      return;
    }
    cleanupLongPressTimer();
    longPressTimer = Timer(Duration(milliseconds: config.longPressAckTime), () {
      longPressTimer = null;
      if (c.isDisposed) {
        return;
      }
      if (state == GState.pointerDown && touchCount == 1 && touches[0].id == touch.id && inLongPressRange(touches[0])) {
        _flushPendingTap();
        state = GState.longPress;
        dispatcher.onLongPressStart(c, touches[0].latestEvent);
      }
    });
  }

  bool inLongPressRange(GTouch touch) {
    return (touch.currentOffset - touch.startOffset).distanceSquared < config.longPressMaxDistanceSquared;
  }

  void startDoubleTapTimer(Context c, PointerEvent event) {
    cleanupDoubleTimer();
    _pendingTapContext = c;
    _pendingTapEvent = event;
    _pendingTapPos = event.localPosition;
    doubleTapTimer = Timer(Duration(milliseconds: config.doubleTapAckTime), () {
      final tapContext = _pendingTapContext;
      final tapEvent = _pendingTapEvent;
      doubleTapTimer = null;
      _pendingTapContext = null;
      _pendingTapEvent = null;
      _pendingTapPos = null;
      if (config.ignoreTapOnDoubleTap && tapContext != null && tapEvent != null && !tapContext.isDisposed) {
        callOnTap(tapContext, tapEvent);
      }
    });
  }

  void _flushPendingTap() {
    final tapContext = _pendingTapContext;
    final tapEvent = _pendingTapEvent;
    final hadTimer = doubleTapTimer != null;
    cleanupDoubleTimer();
    if (hadTimer && config.ignoreTapOnDoubleTap && tapContext != null && tapEvent != null && !tapContext.isDisposed) {
      callOnTap(tapContext, tapEvent);
    }
  }

  void cleanupTimer() {
    cleanupDoubleTimer();
    cleanupLongPressTimer();
  }

  void cleanupLongPressTimer() {
    if (longPressTimer != null) {
      longPressTimer!.cancel();
      longPressTimer = null;
    }
  }

  void cleanupDoubleTimer() {
    doubleTapTimer?.cancel();
    doubleTapTimer = null;
    _pendingTapContext = null;
    _pendingTapEvent = null;
    _pendingTapPos = null;
  }

  void callOnTap(Context c, PointerEvent event) {
    dispatcher.onTap(c, event);
  }

  GTouch? _touchOf(int pointer) {
    for (var i = 0; i < touches.length; i++) {
      final touch = touches[i];
      if (touch.id == pointer) {
        return touch;
      }
    }
    return null;
  }

  GTouch? _removeTouch(int pointer) {
    for (var i = 0; i < touches.length; i++) {
      if (touches[i].id == pointer) {
        return touches.removeAt(i);
      }
    }
    return null;
  }

  int get touchCount => touches.length;
}

@internal
class GTouch {
  final int id;
  final PointerDeviceKind kind;
  Offset startOffset;
  Offset currentOffset;
  PointerEvent latestEvent;
  bool exceededTapSlop = false;
  VelocityTracker? _velocityTracker;

  GTouch(this.id, this.kind, this.startOffset, this.latestEvent) : currentOffset = startOffset;

  void addVelocityPosition(Duration timeStamp, Offset position) {
    (_velocityTracker ??= VelocityTracker.withKind(kind)).addPosition(timeStamp, position);
  }

  void resetVelocityTracker() {
    _velocityTracker = null;
  }

  Velocity getVelocity() {
    return _velocityTracker?.getVelocity() ?? Velocity.zero;
  }
}

enum GState { pointerDown, moveStart, zoomStart, zooming, longPress, panZoom, unknown }
