import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import '../graph_view.dart';
import 'graph_interaction.dart';
import 'hit_test.dart';

/// 统一处理节点拖拽、点击固定和释放固定
class GNodePinInteraction<V, E> extends GraphInteraction<V, E> {
  final bool enableDrag;
  final bool pinOnDragEnd;
  final bool toggleOnTap;
  GraphNodeHitResult<V, E>? _active;
  int? _pointer;
  int? _tapPointer;
  bool _primaryTap = false;
  bool _dragged = false;
  Offset _offset = Offset.zero;
  MouseCursor? _previousCursor;
  Context? _dragContext;
  Offset? _lastHitPos;
  GraphNodeHitResult<V, E>? _lastHit;

  GNodePinInteraction({
    super.markId,
    super.selection,
    super.enable,
    this.enableDrag = true,
    this.pinOnDragEnd = false,
    this.toggleOnTap = true,
  }) : super(
         events: const [
           TriggerEvent.point,
           TriggerEvent.drag,
           TriggerEvent.tap,
         ],
       );

  @override
  Priority get priority => Priority.highest;

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _lastHitPos = null;
      _lastHit = null;
      _release(cancelled: true);
    }
  }

  @override
  GestureDragBehavior get dragBehavior => GestureDragBehavior.captureOnStart;

  GraphNodeHitResult<V, E>? _hitNode(
    Context c,
    Offset position, {
    bool reuseLast = false,
  }) {
    if (reuseLast && _lastHitPos == position) {
      final cached = _lastHit;
      _lastHitPos = null;
      _lastHit = null;
      if (cached != null && cached.isCurrent) return cached;
    }
    final hit = hitNode(c, position);
    if (hit == null ||
        hit.view.graphLayout.nodeDragPosition(hit.runtime, hit.node) == null) {
      _lastHitPos = null;
      _lastHit = null;
      return null;
    }
    _lastHitPos = position;
    _lastHit = hit;
    return hit;
  }

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      !isDisposed &&
      (_active != null ||
          (enable &&
              (enableDrag || toggleOnTap) &&
              _hitNode(c, globalOffset) != null));

  @override
  bool intercept(Context c, Offset globalOffset) =>
      enable && enableDrag && _active != null;

  @override
  void onPoint(Context c, PointerEvent event) {
    if (_active != null && (!enable || !_active!.isCurrent)) {
      _release(cancelled: true);
    }
    if (event is PointerDownEvent && _pointer == null) {
      _tapPointer = event.pointer;
      _primaryTap = event.buttons == kPrimaryButton;
      if (!enable || !enableDrag || !_primaryTap) return;
      final hit = _hitNode(c, event.localPosition, reuseLast: true);
      if (hit == null) return;
      _active = hit;
      _pointer = event.pointer;
      _dragged = false;
      _dragContext = c;
      _offset =
          hit.view.graphLayout.nodeDragPosition(hit.runtime, hit.node)! -
          hit.localPosition;
      hit.view.graphLayout.startNodeDrag(hit.view, hit.runtime, hit.node);
      _previousCursor = c.controller.mouseCursorObs.value;
      c.controller.mouseCursorObs.value = SystemMouseCursors.grabbing;
    } else if (event.pointer == _pointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      _release(cancelled: event is PointerCancelEvent);
    }
  }

  @override
  void onScrollStart(Context c, GestureEvent event) => onScrollUpdate(c, event);

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    final hit = _active;
    if (hit == null || event.rawEvent.pointer != _pointer) return;
    if (!enable || !hit.isCurrent) {
      _release(cancelled: true);
      return;
    }
    _dragged = true;
    final position =
        hit.view.globalToLocal(event.position, includeScroll: true) + _offset;
    hit.view.graphLayout.dragNode(hit.view, hit.runtime, hit.node, position);
    hit.view.scheduleRefreshNodePositions(node: hit.node);
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    if (event.rawEvent.pointer == _pointer) {
      _release(cancelled: event.rawEvent is PointerCancelEvent);
    }
  }

  void _release({required bool cancelled}) {
    final hit = _active;
    if (hit == null) return;
    final layout = hit.view.graphLayout;
    layout.endNodeDrag(hit.view, hit.runtime, hit.node);
    if (!cancelled && _dragged && pinOnDragEnd && hit.isCurrent) {
      layout.pinNode(hit.view, hit.runtime, hit.node);
    }
    final controller = _dragContext!.controller;
    final previousCursor = _previousCursor!;
    void restoreCursor() {
      if (!controller.isDisposed &&
          controller.mouseCursorObs.value == SystemMouseCursors.grabbing) {
        controller.mouseCursorObs.value = previousCursor;
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => restoreCursor());
    } else {
      restoreCursor();
    }
    _active = null;
    _pointer = null;
    _dragContext = null;
    _previousCursor = null;
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!enable ||
        !toggleOnTap ||
        (_tapPointer == event.rawEvent.pointer && !_primaryTap)) {
      return;
    }
    final hit = _hitNode(c, event.position);
    if (hit != null) togglePin(hit.node, view: hit.view);
  }

  GraphView<V, E>? _viewOf(Vertex<V> node, GraphView<V, E>? requested) {
    final c = contextOrNull;
    final candidates = requested == null
        ? (c == null || c.isDisposed ? <GraphView<V, E>>[] : graphViews(c))
        : [requested];
    for (final view in candidates) {
      if (view.isDisposed || (markId != null && view.mark.id != markId)) {
        continue;
      }
      final runtime = view.renderData;
      if (runtime == null ||
          (selection != null && !identical(runtime.data, selection!.graph))) {
        continue;
      }
      if (identical(runtime.data.vertexOfNull(node.id), node)) return view;
    }
    return null;
  }

  bool isPinned(Vertex<V> node, {GraphView<V, E>? view}) {
    final target = _viewOf(node, view);
    return target != null &&
        target.graphLayout.isNodePinned(target.renderData!, node);
  }

  bool pinNode(Vertex<V> node, {GraphView<V, E>? view}) {
    final target = _viewOf(node, view);
    if (target == null) return false;
    final runtime = target.renderData!;
    if (target.graphLayout.isNodePinned(runtime, node)) return false;
    if (!target.graphLayout.pinNode(target, runtime, node)) return false;
    target.graphLayout.onNodePinChanged(target, runtime);
    target.scheduleRefreshNodePositions(node: node);
    return true;
  }

  bool unpinNode(Vertex<V> node, {GraphView<V, E>? view}) {
    final target = _viewOf(node, view);
    if (target == null ||
        !target.graphLayout.unpinNode(target.renderData!, node)) {
      return false;
    }
    target.graphLayout.onNodePinChanged(target, target.renderData!);
    target.scheduleRefreshNodePositions(node: node);
    return true;
  }

  bool togglePin(Vertex<V> node, {GraphView<V, E>? view}) =>
      isPinned(node, view: view)
      ? unpinNode(node, view: view)
      : pinNode(node, view: view);

  /// 释放当前作用范围内全部固定节点，包括布局预先设置的固定坐标
  int releaseAll() {
    _release(cancelled: true);
    final c = contextOrNull;
    if (c == null || c.isDisposed) return 0;
    var count = 0;
    for (final view in graphViews(c)) {
      final runtime = view.renderData;
      if (runtime == null) continue;
      var changed = false;
      for (final node in runtime.vertexList) {
        if (view.graphLayout.unpinNode(runtime, node)) {
          count++;
          changed = true;
        }
      }
      if (changed) {
        view.graphLayout.onNodePinChanged(view, runtime);
        view.scheduleRefreshNodePositions();
      }
    }
    return count;
  }

  @override
  void onGraphLayoutChanged(GraphView<V, E> view) {
    _lastHitPos = null;
    _lastHit = null;
    if (_active?.view == view && !_active!.isCurrent) _release(cancelled: true);
  }

  @override
  void onDetach(Context context) {
    _lastHitPos = null;
    _lastHit = null;
    _release(cancelled: true);
    super.onDetach(context);
  }
}

/// 兼容原有拖拽入口，行为统一由节点固定交互实现
class GNodeDragInteraction<V, E> extends GNodePinInteraction<V, E> {
  GNodeDragInteraction({super.markId, super.enable})
    : super(toggleOnTap: false);
}
