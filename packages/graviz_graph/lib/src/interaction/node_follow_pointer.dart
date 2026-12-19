import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';

import '../graph_view.dart';
import 'graph_interaction.dart';
import 'hit_test.dart';

/// 在图内移动指针时让指定节点跟随，无需命中节点本身
class GNodeFollowPointerInteraction<V, E> extends GraphInteraction<V, E> {
  final String nodeId;

  /// 正常结束跟随后保留固定位置，取消或销毁时只恢复原有固定状态
  final bool pinOnEnd;

  GraphNodeHitResult<V, E>? _active;
  int? _pointer;

  GNodeFollowPointerInteraction({
    required this.nodeId,
    super.markId,
    super.enable,
    this.pinOnEnd = false,
    super.events = const [TriggerEvent.point, TriggerEvent.hover],
    super.selection,
  }) : super();

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      !isDisposed && (_active != null || super.hitTest(c, globalOffset));

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) _release(cancelled: true);
  }

  @override
  void onPoint(Context c, PointerEvent event) {
    if (_active != null && (!enable || !_active!.isCurrent)) {
      _release(cancelled: true);
    }
    if (!enable || isDisposed) return;
    if (event is PointerDownEvent &&
        _pointer == null &&
        event.buttons == kPrimaryButton) {
      _follow(c, event.localPosition);
      if (_active != null) _pointer = event.pointer;
    } else if (event.pointer == _pointer) {
      if (event is PointerMoveEvent) {
        _follow(c, event.localPosition);
      } else if (event is PointerUpEvent || event is PointerCancelEvent) {
        _release(cancelled: event is PointerCancelEvent);
      }
    }
  }

  @override
  void onHoverStart(Context c, GestureEvent event) => onHoverUpdate(c, event);

  @override
  void onHoverUpdate(Context c, GestureEvent event) {
    if (_pointer == null) _follow(c, event.position);
  }

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    if (_pointer == null) _release(cancelled: !enable);
  }

  GraphNodeHitResult<V, E>? _target(Context c, Offset position) {
    GraphNodeHitResult<V, E>? target;
    for (final view in graphViews(c)) {
      if (!view.isInteractive ||
          !view.hasSize ||
          !view.globalBox.contains(position)) {
        continue;
      }
      final runtime = view.renderData;
      final node = runtime?.data.vertexOfNull(nodeId);
      if (runtime == null || node == null) continue;
      final element = runtime.element(node);
      if (element == null ||
          element.removed ||
          view.graphLayout.nodeDragPosition(runtime, node) == null) {
        continue;
      }
      if (target != null && view.zIndex < target.view.zIndex) continue;
      target = GraphNodeHitResult<V, E>(
        view: view,
        runtime: runtime,
        globalPosition: position,
        localPosition: view.globalToLocal(position, includeScroll: true),
        node: node,
        element: element,
      );
    }
    return target;
  }

  void _follow(Context c, Offset position) {
    if (!enable || isDisposed || (_active != null && !_active!.isCurrent)) {
      _release(cancelled: true);
      return;
    }
    // 按下后继续跟随当前视图，允许移出图表并接收释放事件
    final target = _pointer != null ? _active : _target(c, position);
    if (target == null) {
      _release(cancelled: false);
      return;
    }
    if (_active?.view != target.view || _active?.runtime != target.runtime) {
      _release(cancelled: false);
      _active = target;
      target.view.graphLayout.startNodeDrag(
        target.view,
        target.runtime,
        target.node,
      );
    }
    final local = target.view.globalToLocal(position, includeScroll: true);
    target.view.graphLayout.dragNode(
      target.view,
      target.runtime,
      target.node,
      local,
    );
    target.view.scheduleRefreshNodePositions(node: target.node);
  }

  void _release({required bool cancelled}) {
    final active = _active;
    _active = null;
    _pointer = null;
    if (active == null) return;
    final layout = active.view.graphLayout;
    layout.endNodeDrag(active.view, active.runtime, active.node);
    if (!cancelled &&
        pinOnEnd &&
        active.isCurrent &&
        layout.pinNode(active.view, active.runtime, active.node)) {
      layout.onNodePinChanged(active.view, active.runtime);
      active.view.scheduleRefreshNodePositions(node: active.node);
    }
  }

  @override
  void onGraphLayoutChanged(GraphView<V, E> view) {
    if (_active?.view == view && !_active!.isCurrent) _release(cancelled: true);
  }

  @override
  void onDetach(Context context) {
    _release(cancelled: true);
    super.onDetach(context);
  }
}
