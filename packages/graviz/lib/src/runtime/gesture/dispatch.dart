import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import 'handler.dart';

final class GestureDispatcher implements Disposable {
  static const List<GestureNode> _emptyNodes = <GestureNode>[];

  late final GestureHandler _handler = GestureHandler(this);

  final GestureConfig config;

  /// 按 GestureCategory.index 索引的写时复制有序节点表（高优先级在前）
  final List<List<GestureNode>> _nodesByCategory = List<List<GestureNode>>.filled(
    GestureCategory.values.length,
    _emptyNodes,
  );

  /// 按 GestureCategory.index 索引的当前活跃节点表（写时复制，遍历期免疫并发修改）
  final List<List<GestureNode>?> _callingByCategory = List<List<GestureNode>?>.filled(
    GestureCategory.values.length,
    null,
  );

  /// 每次手势结束/重置/销毁递增，用于拦截回调重入后的陈旧派发
  final List<int> _categoryGenerations = List<int>.filled(
    GestureCategory.values.length,
    0,
  );

  /// 在 onScrollStart 时以 captureOnStart 捕获的节点，与 discardOnLeave 节点隔离管理
  List<GestureNode>? _capturedScrollNodes;

  /// 记录每个节点当前注册的手势位掩码（bit = 1 << GestureCategory.index）
  Map<GestureNode, int> _typeMaskMap = Map<GestureNode, int>.identity();

  Offset? _lastHoverPos;
  int? _lastHoverDevice;

  GestureDispatcher(this.config);

  bool _isRegistered(GestureNode node, GestureCategory category) {
    final mask = _typeMaskMap[node];
    return mask != null && (mask & (1 << category.index)) != 0;
  }

  static bool _containsIdentical(List<GestureNode>? list, GestureNode node) {
    if (list == null) {
      return false;
    }
    for (var i = 0; i < list.length; i++) {
      if (identical(list[i], node)) {
        return true;
      }
    }
    return false;
  }

  static bool _sameNodeList(List<GestureNode> a, List<GestureNode> b) {
    final len = a.length;
    if (len != b.length) {
      return false;
    }
    for (var i = 0; i < len; i++) {
      if (!identical(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }

  static List<GestureNode> _insertSortedCopy(List<GestureNode> current, GestureNode node) {
    final len = current.length;
    if (len == 0) {
      return <GestureNode>[node];
    }

    // 检查节点是否已存在且当前位置已经满足有序约束，满足则零分配直接复用
    var existingIndex = -1;
    for (var i = 0; i < len; i++) {
      if (identical(current[i], node)) {
        existingIndex = i;
        break;
      }
    }
    if (existingIndex != -1) {
      final prevOk = existingIndex == 0 || _compareGestureNode(current[existingIndex - 1], node) < 0;
      final nextOk = existingIndex == len - 1 || _compareGestureNode(node, current[existingIndex + 1]) < 0;
      if (prevOk && nextOk) {
        return current;
      }
    }

    final next = <GestureNode>[];
    var inserted = false;
    for (var i = 0; i < len; i++) {
      if (i == existingIndex) {
        continue;
      }
      final item = current[i];
      if (!inserted && _compareGestureNode(node, item) < 0) {
        next.add(node);
        inserted = true;
      }
      next.add(item);
    }
    if (!inserted) {
      next.add(node);
    }
    return next;
  }

  static List<GestureNode> _removeFromNodesCopy(List<GestureNode> current, GestureNode node) {
    final len = current.length;
    var index = -1;
    for (var i = 0; i < len; i++) {
      if (identical(current[i], node)) {
        index = i;
        break;
      }
    }
    if (index == -1) {
      return current;
    }
    if (len == 1) {
      return _emptyNodes;
    }
    final next = List<GestureNode>.of(current);
    next.removeAt(index);
    return next;
  }

  static List<GestureNode>? _removeFromCallingCopy(List<GestureNode>? current, GestureNode node) {
    if (current == null) {
      return null;
    }
    final len = current.length;
    var index = -1;
    for (var i = 0; i < len; i++) {
      if (identical(current[i], node)) {
        index = i;
        break;
      }
    }
    if (index == -1) {
      return current;
    }
    if (len == 1) {
      return null;
    }
    final next = List<GestureNode>.of(current);
    next.removeAt(index);
    return next;
  }

  void addGestureNode(Object gesture) {
    final node = _resolveGestureNode(gesture);
    if (node == null) {
      logW("only support GestureMixin or GestureNode");
      return;
    }

    final newMask = node._getGestureSupportMask();
    final oldMask = _typeMaskMap[node] ?? 0;

    final removedMask = oldMask & ~newMask;
    final scrollIdx = GestureCategory.scroll.index;

    for (var idx = 0; idx < GestureCategory.values.length; idx++) {
      final bit = 1 << idx;
      if ((removedMask & bit) != 0) {
        _nodesByCategory[idx] = _removeFromNodesCopy(_nodesByCategory[idx], node);
        _callingByCategory[idx] = _removeFromCallingCopy(_callingByCategory[idx], node);
        if (idx == scrollIdx) {
          _capturedScrollNodes = _removeFromCallingCopy(_capturedScrollNodes, node);
        }
      } else if ((newMask & bit) != 0) {
        // 新增或可能存在动态 priority 变化：_insertSortedCopy 在位置未变时零分配复用
        _nodesByCategory[idx] = _insertSortedCopy(_nodesByCategory[idx], node);
      }
    }

    if (newMask == 0) {
      _typeMaskMap.remove(node);
    } else {
      _typeMaskMap[node] = newMask;
    }
  }

  void removeGestureNode(Object gesture) {
    final node = _resolveGestureNode(gesture);
    if (node == null) {
      logW("only support GestureMixin or GestureNode");
      return;
    }

    final oldMask = _typeMaskMap.remove(node);
    if (oldMask == null || oldMask == 0) {
      return;
    }

    final scrollIdx = GestureCategory.scroll.index;
    for (var idx = 0; idx < GestureCategory.values.length; idx++) {
      if ((oldMask & (1 << idx)) == 0) {
        continue;
      }
      _nodesByCategory[idx] = _removeFromNodesCopy(_nodesByCategory[idx], node);
      _callingByCategory[idx] = _removeFromCallingCopy(_callingByCategory[idx], node);
      if (idx == scrollIdx) {
        _capturedScrollNodes = _removeFromCallingCopy(_capturedScrollNodes, node);
      }
    }
  }

  GestureNode? _resolveGestureNode(Object gesture) {
    if (gesture is ViewGestureMixin) {
      return gesture.gestureNode;
    }
    if (gesture is GestureNode) {
      return gesture;
    }
    return null;
  }

  void dispatchGestureEvent(Context c, PointerEvent event, HitTestEntry entry) {
    if (_nodesByCategory[GestureCategory.point.index].isNotEmpty) {
      onPoint(c, event);
    }

    // 按实际触发频率排序：Move/Hover 最高频前置
    if (event is PointerMoveEvent) {
      _handler.onPointerMove(c, event);
      return;
    }
    if (event is PointerHoverEvent) {
      onHoverMove(c, event);
      return;
    }
    if (event is PointerDownEvent) {
      _handler.onPointerDown(c, event);
      return;
    }
    if (event is PointerUpEvent) {
      _handler.onPointerUp(c, event);
      return;
    }
    if (event is PointerSignalEvent) {
      _handler.onPointerSignal(c, event);
      return;
    }
    if (event is PointerPanZoomUpdateEvent) {
      _handler.onPointerPanZoomUpdate(c, event);
      return;
    }
    if (event is PointerPanZoomStartEvent) {
      _handler.onPointerPanZoomStart(c, event);
      return;
    }
    if (event is PointerPanZoomEndEvent) {
      _handler.onPointerPanZoomEnd(c, event);
      return;
    }
    if (event is PointerCancelEvent) {
      _handler.onPointerCancel(c, event);
      return;
    }
    if (event is PointerEnterEvent) {
      onHoverStart(c, event);
      return;
    }
    if (event is PointerExitEvent) {
      onHoverEnd(c, event);
      return;
    }
  }

  KeyEventResult dispatchKeyEvent(Context c, KeyEvent event) {
    if (event is KeyDownEvent) {
      return onKeyDown(c, event);
    }
    if (event is KeyUpEvent) {
      return onKeyUp(c, event);
    }
    if (event is KeyRepeatEvent) {
      return onKeyRepeat(c, event);
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _handler.dispose();
    for (var i = 0; i < GestureCategory.values.length; i++) {
      _nodesByCategory[i] = _emptyNodes;
      _callingByCategory[i] = null;
      _categoryGenerations[i]++;
    }
    _capturedScrollNodes = null;
    _lastHoverPos = null;
    _lastHoverDevice = null;

    final oldTypeMaskMap = _typeMaskMap;
    _typeMaskMap = Map<GestureNode, int>.identity();
    for (final gesture in oldTypeMaskMap.keys) {
      gesture.clearGestureListener();
    }
  }

  /// ===== 按键事件 ====

  KeyEventResult onKeyDown(Context c, KeyDownEvent event) {
    final nodes = _nodesByCategory[GestureCategory.keyDown.index];
    if (nodes.isEmpty) {
      return KeyEventResult.ignored;
    }
    for (var i = 0; i < nodes.length; i++) {
      final gesture = nodes[i];
      if (!_isRegistered(gesture, GestureCategory.keyDown)) {
        continue;
      }
      final res = gesture._keyDown?.call(c, event);
      if (res != null && res != KeyEventResult.ignored) {
        return res;
      }
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult onKeyUp(Context c, KeyUpEvent event) {
    final nodes = _nodesByCategory[GestureCategory.keyUp.index];
    if (nodes.isEmpty) {
      return KeyEventResult.ignored;
    }
    for (var i = 0; i < nodes.length; i++) {
      final gesture = nodes[i];
      if (!_isRegistered(gesture, GestureCategory.keyUp)) {
        continue;
      }
      final res = gesture._keyUp?.call(c, event);
      if (res != null && res != KeyEventResult.ignored) {
        return res;
      }
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult onKeyRepeat(Context c, KeyRepeatEvent event) {
    final nodes = _nodesByCategory[GestureCategory.keyRepeat.index];
    if (nodes.isEmpty) {
      return KeyEventResult.ignored;
    }
    for (var i = 0; i < nodes.length; i++) {
      final gesture = nodes[i];
      if (!_isRegistered(gesture, GestureCategory.keyRepeat)) {
        continue;
      }
      final res = gesture._keyRepeat?.call(c, event);
      if (res != null && res != KeyEventResult.ignored) {
        return res;
      }
    }
    return KeyEventResult.ignored;
  }

  /// 指针事件
  void onPoint(Context c, PointerEvent e) {
    final hits = _findHitNodes(c, e.localPosition, GestureCategory.point);
    for (var i = 0; i < hits.length; i++) {
      final gesture = hits[i];
      if (_isRegistered(gesture, GestureCategory.point)) {
        gesture._point?.call(c, e);
      }
    }
  }

  /// ========= 鼠标悬停 ==========================

  void onHoverStart(Context c, PointerEnterEvent event) {
    _lastHoverPos = event.localPosition;
    _lastHoverDevice = event.device;
    final hoverIdx = GestureCategory.hover.index;
    final newHits = _findHitNodes(c, event.localPosition, GestureCategory.hover);
    final calling = _callingByCategory[hoverIdx];

    if (calling == null || calling.isEmpty) {
      if (newHits.isEmpty) {
        return;
      }
      _callingByCategory[hoverIdx] = newHits;
      final gen = _categoryGenerations[hoverIdx];
      final e = GestureEvent(rawEvent: event, type: GestureType.hoverStart);
      for (var i = 0; i < newHits.length; i++) {
        if (_categoryGenerations[hoverIdx] != gen) {
          return;
        }
        final gesture = newHits[i];
        if (_isRegistered(gesture, GestureCategory.hover)) {
          gesture._hoverStart?.call(c, e);
        }
      }
      return;
    }

    _dispatchHoverDiff(c, event, calling, newHits);
  }

  void onHoverMove(Context c, PointerHoverEvent event) {
    final lastPos = _lastHoverPos;
    if (lastPos != null && _lastHoverDevice == event.device) {
      final minDistSq = config.hoverMinDistanceSquared;
      final distSq = (event.localPosition - lastPos).distanceSquared;
      if (minDistSq > 0 ? distSq <= minDistSq : distSq == 0) {
        return;
      }
    }
    // 只记录已派发的位置，让连续的亚像素位移能够累积
    _lastHoverPos = event.localPosition;
    _lastHoverDevice = event.device;

    final hoverIdx = GestureCategory.hover.index;
    final newHits = _findHitNodes(c, event.localPosition, GestureCategory.hover);
    final calling = _callingByCategory[hoverIdx];
    if (newHits.isEmpty && (calling == null || calling.isEmpty)) {
      return;
    }

    // 99% 热路径：命中节点序列未变，零 Diff / 零集合重建
    if (calling != null && _sameNodeList(calling, newHits)) {
      final gen = _categoryGenerations[hoverIdx];
      final e = GestureEvent(type: GestureType.hoverMove, rawEvent: event);
      for (var i = 0; i < calling.length; i++) {
        if (_categoryGenerations[hoverIdx] != gen) {
          return;
        }
        final node = calling[i];
        if (_isRegistered(node, GestureCategory.hover) && _containsIdentical(_callingByCategory[hoverIdx], node)) {
          node._hoverUpdate?.call(c, e);
        }
      }
      return;
    }

    _dispatchHoverDiff(c, event, calling, newHits);
  }

  void _dispatchHoverDiff(
    Context c,
    PointerEvent event,
    List<GestureNode>? calling,
    List<GestureNode> newHits,
  ) {
    final hoverIdx = GestureCategory.hover.index;
    final diff = _diffNodes(calling, newHits);
    _callingByCategory[hoverIdx] = newHits.isEmpty ? null : newHits;
    final gen = _categoryGenerations[hoverIdx];

    if (diff.removed.isNotEmpty) {
      final endEvent = GestureEvent(type: GestureType.hoverEnd, rawEvent: event);
      for (var i = 0; i < diff.removed.length; i++) {
        if (_categoryGenerations[hoverIdx] != gen) {
          return;
        }
        final node = diff.removed[i];
        if (_isRegistered(node, GestureCategory.hover)) {
          node._hoverEnd?.call(c, endEvent);
        }
      }
    }

    if (diff.kept.isNotEmpty) {
      final moveEvent = GestureEvent(type: GestureType.hoverMove, rawEvent: event);
      for (var i = 0; i < diff.kept.length; i++) {
        if (_categoryGenerations[hoverIdx] != gen) {
          return;
        }
        final node = diff.kept[i];
        if (_isRegistered(node, GestureCategory.hover) && _containsIdentical(_callingByCategory[hoverIdx], node)) {
          node._hoverUpdate?.call(c, moveEvent);
        }
      }
    }

    if (diff.added.isNotEmpty) {
      final startEvent = GestureEvent(type: GestureType.hoverStart, rawEvent: event);
      for (var i = 0; i < diff.added.length; i++) {
        if (_categoryGenerations[hoverIdx] != gen) {
          return;
        }
        final node = diff.added[i];
        if (_isRegistered(node, GestureCategory.hover) && _containsIdentical(_callingByCategory[hoverIdx], node)) {
          node._hoverStart?.call(c, startEvent);
        }
      }
    }
  }

  void onHoverEnd(Context c, PointerExitEvent event) {
    _lastHoverPos = null;
    _lastHoverDevice = null;
    final hoverIdx = GestureCategory.hover.index;
    _categoryGenerations[hoverIdx]++;
    final calling = _callingByCategory[hoverIdx];
    _callingByCategory[hoverIdx] = null;
    if (calling == null || calling.isEmpty) {
      return;
    }

    final e = GestureEvent(type: GestureType.hoverEnd, rawEvent: event);
    for (var i = 0; i < calling.length; i++) {
      final ele = calling[i];
      if (_isRegistered(ele, GestureCategory.hover)) {
        ele._hoverEnd?.call(c, e);
      }
    }
  }

  void onTap(Context c, PointerEvent event) {
    final hits = _findHitNodes(c, event.localPosition, GestureCategory.tap);
    if (hits.isEmpty) {
      return;
    }
    final e = GestureEvent(type: GestureType.tap, rawEvent: event);
    for (var i = 0; i < hits.length; i++) {
      final ele = hits[i];
      if (_isRegistered(ele, GestureCategory.tap)) {
        ele._tap?.call(c, e);
      }
    }
  }

  void onDoubleTap(Context c, PointerEvent event) {
    final hits = _findHitNodes(c, event.localPosition, GestureCategory.doubleTap);
    if (hits.isEmpty) {
      return;
    }
    final e = GestureEvent(type: GestureType.doubleTap, rawEvent: event);
    for (var i = 0; i < hits.length; i++) {
      final ele = hits[i];
      if (_isRegistered(ele, GestureCategory.doubleTap)) {
        ele._doubleTap?.call(c, e);
      }
    }
  }

  /// ========= 长按事件 ==========================

  void onLongPressStart(Context c, PointerEvent event) {
    final idx = GestureCategory.longPress.index;
    _categoryGenerations[idx]++;
    final newHits = _findHitNodes(c, event.localPosition, GestureCategory.longPress);
    if (newHits.isEmpty) {
      _callingByCategory[idx] = null;
      return;
    }
    _callingByCategory[idx] = newHits;
    final gen = _categoryGenerations[idx];
    final e = GestureEvent(type: GestureType.longPressStart, rawEvent: event);
    for (var i = 0; i < newHits.length; i++) {
      if (_categoryGenerations[idx] != gen) {
        return;
      }
      final ele = newHits[i];
      if (_isRegistered(ele, GestureCategory.longPress)) {
        ele._longPressStart?.call(c, e);
      }
    }
  }

  void onLongPressUpdate(Context c, PointerMoveEvent event) {
    final idx = GestureCategory.longPress.index;
    final newHits = _findHitNodes(c, event.localPosition, GestureCategory.longPress);
    final calling = _callingByCategory[idx];
    if (newHits.isEmpty && (calling == null || calling.isEmpty)) {
      return;
    }

    if (calling != null && _sameNodeList(calling, newHits)) {
      final gen = _categoryGenerations[idx];
      final e = GestureEvent(type: GestureType.longPressMove, rawEvent: event);
      for (var i = 0; i < calling.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = calling[i];
        if (_isRegistered(node, GestureCategory.longPress) && _containsIdentical(_callingByCategory[idx], node)) {
          node._longPressUpdate?.call(c, e);
        }
      }
      return;
    }

    final diff = _diffNodes(calling, newHits);
    _callingByCategory[idx] = newHits.isEmpty ? null : newHits;
    final gen = _categoryGenerations[idx];

    for (var i = 0; i < diff.removed.length; i++) {
      if (_categoryGenerations[idx] != gen) {
        return;
      }
      final node = diff.removed[i];
      if (_isRegistered(node, GestureCategory.longPress)) {
        node._longPressEnd?.call(c);
      }
    }

    if (diff.kept.isNotEmpty) {
      final moveEvent = GestureEvent(type: GestureType.longPressMove, rawEvent: event);
      for (var i = 0; i < diff.kept.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.kept[i];
        if (_isRegistered(node, GestureCategory.longPress) && _containsIdentical(_callingByCategory[idx], node)) {
          node._longPressUpdate?.call(c, moveEvent);
        }
      }
    }

    if (diff.added.isNotEmpty) {
      final startEvent = GestureEvent(type: GestureType.longPressStart, rawEvent: event);
      for (var i = 0; i < diff.added.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.added[i];
        if (_isRegistered(node, GestureCategory.longPress) && _containsIdentical(_callingByCategory[idx], node)) {
          node._longPressStart?.call(c, startEvent);
        }
      }
    }
  }

  void onLongPressEnd(Context c) {
    final idx = GestureCategory.longPress.index;
    _categoryGenerations[idx]++;
    final calling = _callingByCategory[idx];
    _callingByCategory[idx] = null;
    if (calling == null || calling.isEmpty) {
      return;
    }
    for (var i = 0; i < calling.length; i++) {
      final ele = calling[i];
      if (_isRegistered(ele, GestureCategory.longPress)) {
        ele._longPressEnd?.call(c);
      }
    }
  }

  /// ========= 拖拽 ==========================

  void onScrollStart(Context c, PointerEvent event) {
    final idx = GestureCategory.scroll.index;
    _categoryGenerations[idx]++;
    final newHits = _findHitNodes(c, event.localPosition, GestureCategory.scroll);
    if (newHits.isEmpty) {
      _capturedScrollNodes = null;
      _callingByCategory[idx] = null;
      return;
    }

    var capturedCount = 0;
    for (var i = 0; i < newHits.length; i++) {
      if (newHits[i].dragBehavior == GestureDragBehavior.captureOnStart) {
        capturedCount++;
      }
    }

    if (capturedCount == newHits.length) {
      _capturedScrollNodes = newHits;
      _callingByCategory[idx] = null;
    } else if (capturedCount == 0) {
      _capturedScrollNodes = null;
      _callingByCategory[idx] = newHits;
    } else {
      final captured = <GestureNode>[];
      final dynamicNodes = <GestureNode>[];
      for (var i = 0; i < newHits.length; i++) {
        final node = newHits[i];
        if (node.dragBehavior == GestureDragBehavior.captureOnStart) {
          captured.add(node);
        } else {
          dynamicNodes.add(node);
        }
      }
      _capturedScrollNodes = captured;
      _callingByCategory[idx] = dynamicNodes;
    }

    final gen = _categoryGenerations[idx];
    final e = GestureEvent(type: GestureType.scrollStart, rawEvent: event);
    for (var i = 0; i < newHits.length; i++) {
      if (_categoryGenerations[idx] != gen) {
        return;
      }
      final ele = newHits[i];
      if (_isRegistered(ele, GestureCategory.scroll)) {
        ele._scrollStart?.call(c, e);
      }
    }
  }

  void onScrollUpdate(Context c, PointerMoveEvent event) {
    onScrollUpdateWithDelta(c, event, event.localDelta);
  }

  void onScrollSignal(Context c, PointerScrollEvent event) {
    final hits = _findHitNodes(c, event.localPosition, GestureCategory.scroll);
    if (hits.isEmpty) {
      return;
    }
    final e = GestureEvent(
      type: GestureType.scrollMove,
      rawEvent: event,
      delta: event.scrollDelta,
    );
    for (var i = 0; i < hits.length; i++) {
      final node = hits[i];
      if (_isRegistered(node, GestureCategory.scroll)) {
        node._scrollUpdate?.call(c, e);
      }
    }
  }

  void onScrollUpdateWithDelta(Context c, PointerEvent event, Offset delta) {
    final idx = GestureCategory.scroll.index;
    final captured = _capturedScrollNodes;
    if (captured != null) {
      final gen = _categoryGenerations[idx];
      final e = GestureEvent(type: GestureType.scrollMove, rawEvent: event, delta: delta);
      // _capturedScrollNodes 采用写时复制，遍历期免疫 removeGestureNode 并发修改
      for (var i = 0; i < captured.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = captured[i];
        if (!_isRegistered(node, GestureCategory.scroll)) {
          continue;
        }
        if (!_containsIdentical(_capturedScrollNodes, node)) {
          continue;
        }
        node._scrollUpdate?.call(c, e);
      }

      // 若起手同时命中了非拦截的 captureOnStart 节点与 discardOnLeave 节点，后者仍按离开即结束语义更新
      final coHitDynamic = _callingByCategory[idx];
      if (coHitDynamic != null && _categoryGenerations[idx] == gen) {
        _updateCoHitDiscardNodes(c, event, delta, e, coHitDynamic, gen);
      }
      return;
    }

    final newHits = _findHitNodes(c, event.localPosition, GestureCategory.scroll);
    final calling = _callingByCategory[idx];
    if (newHits.isEmpty && (calling == null || calling.isEmpty)) {
      return;
    }

    if (calling != null && _sameNodeList(calling, newHits)) {
      final gen = _categoryGenerations[idx];
      final e = GestureEvent(type: GestureType.scrollMove, rawEvent: event, delta: delta);
      for (var i = 0; i < calling.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = calling[i];
        if (_isRegistered(node, GestureCategory.scroll) && _containsIdentical(_callingByCategory[idx], node)) {
          node._scrollUpdate?.call(c, e);
        }
      }
      return;
    }

    final diff = _diffNodes(calling, newHits);
    _callingByCategory[idx] = newHits.isEmpty ? null : newHits;
    final gen = _categoryGenerations[idx];

    if (diff.removed.isNotEmpty) {
      final endE = GestureEvent(type: GestureType.scrollEnd, rawEvent: event, delta: delta);
      for (var i = 0; i < diff.removed.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.removed[i];
        if (_isRegistered(node, GestureCategory.scroll)) {
          node._scrollEnd?.call(c, endE);
        }
      }
    }

    if (diff.kept.isNotEmpty) {
      final moveE = GestureEvent(type: GestureType.scrollMove, rawEvent: event, delta: delta);
      for (var i = 0; i < diff.kept.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.kept[i];
        if (_isRegistered(node, GestureCategory.scroll) && _containsIdentical(_callingByCategory[idx], node)) {
          node._scrollUpdate?.call(c, moveE);
        }
      }
    }

    if (diff.added.isNotEmpty) {
      final startE = GestureEvent(type: GestureType.scrollStart, rawEvent: event, delta: delta);
      for (var i = 0; i < diff.added.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.added[i];
        if (_isRegistered(node, GestureCategory.scroll) && _containsIdentical(_callingByCategory[idx], node)) {
          node._scrollStart?.call(c, startE);
        }
      }
    }
  }

  void _updateCoHitDiscardNodes(
    Context c,
    PointerEvent event,
    Offset delta,
    GestureEvent moveEvent,
    List<GestureNode> dynamicNodes,
    int gen,
  ) {
    final idx = GestureCategory.scroll.index;
    final stillActive = <GestureNode>[];
    final leftNodes = <GestureNode>[];
    for (var i = 0; i < dynamicNodes.length; i++) {
      final node = dynamicNodes[i];
      if (!_isRegistered(node, GestureCategory.scroll) || !_containsIdentical(_callingByCategory[idx], node)) {
        continue;
      }
      if (node.hitTest(c, event.localPosition)) {
        stillActive.add(node);
      } else {
        leftNodes.add(node);
      }
    }
    _callingByCategory[idx] = stillActive.isEmpty ? null : stillActive;

    if (leftNodes.isNotEmpty) {
      final endEvent = GestureEvent(type: GestureType.scrollEnd, rawEvent: event, delta: delta);
      for (var i = 0; i < leftNodes.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = leftNodes[i];
        if (_isRegistered(node, GestureCategory.scroll)) {
          node._scrollEnd?.call(c, endEvent);
        }
      }
    }
    for (var i = 0; i < stillActive.length; i++) {
      if (_categoryGenerations[idx] != gen) {
        return;
      }
      final node = stillActive[i];
      if (_isRegistered(node, GestureCategory.scroll) && _containsIdentical(_callingByCategory[idx], node)) {
        node._scrollUpdate?.call(c, moveEvent);
      }
    }
  }

  void onScrollEnd(Context c, PointerEvent event, Velocity velocity) {
    _finishScroll(c, event, velocity);
  }

  void onScrollCancel(Context c, PointerCancelEvent event) {
    _finishScroll(c, event, Velocity.zero);
  }

  void _finishScroll(Context c, PointerEvent event, Velocity velocity) {
    final idx = GestureCategory.scroll.index;
    _categoryGenerations[idx]++;
    final captured = _capturedScrollNodes;
    final calling = _callingByCategory[idx];
    _capturedScrollNodes = null;
    _callingByCategory[idx] = null;

    if ((captured == null || captured.isEmpty) && (calling == null || calling.isEmpty)) {
      return;
    }
    final e = GestureEvent(type: GestureType.scrollEnd, rawEvent: event, velocity: velocity);
    final targets = _mergeSortedTargets(captured, calling);
    for (var i = 0; i < targets.length; i++) {
      final ele = targets[i];
      if (_isRegistered(ele, GestureCategory.scroll)) {
        ele._scrollEnd?.call(c, e);
      }
    }
  }

  static List<GestureNode> _mergeSortedTargets(List<GestureNode>? a, List<GestureNode>? b) {
    if (a == null || a.isEmpty) {
      return b ?? _emptyNodes;
    }
    if (b == null || b.isEmpty) {
      return a;
    }
    final merged = <GestureNode>[];
    var i = 0;
    var j = 0;
    while (i < a.length && j < b.length) {
      if (_compareGestureNode(a[i], b[j]) <= 0) {
        merged.add(a[i++]);
      } else {
        merged.add(b[j++]);
      }
    }
    while (i < a.length) {
      merged.add(a[i++]);
    }
    while (j < b.length) {
      merged.add(b[j++]);
    }
    return merged;
  }

  /// ========= 缩放 ============================

  void onZoomStart(Context c, PointerEvent event, Offset position) {
    final idx = GestureCategory.zoom.index;
    _categoryGenerations[idx]++;
    final newHits = _findHitNodes(c, position, GestureCategory.zoom);
    if (newHits.isEmpty) {
      _callingByCategory[idx] = null;
      return;
    }
    _callingByCategory[idx] = newHits;
    final gen = _categoryGenerations[idx];
    final e = GestureEvent(type: GestureType.zoomStart, rawEvent: event, focalPoint: position);
    for (var i = 0; i < newHits.length; i++) {
      if (_categoryGenerations[idx] != gen) {
        return;
      }
      final ele = newHits[i];
      if (_isRegistered(ele, GestureCategory.zoom)) {
        ele._zoomStart?.call(c, e);
      }
    }
  }

  void onZoomUpdate(
    Context c,
    PointerEvent e,
    Offset centerOffset,
    double scale,
    double rotation,
  ) {
    final idx = GestureCategory.zoom.index;
    final newHits = _findHitNodes(c, centerOffset, GestureCategory.zoom);
    final calling = _callingByCategory[idx];
    if (newHits.isEmpty && (calling == null || calling.isEmpty)) {
      return;
    }

    if (calling != null && _sameNodeList(calling, newHits)) {
      final gen = _categoryGenerations[idx];
      final event = GestureEvent(
        type: GestureType.zoomUpdate,
        rawEvent: e,
        focalPoint: centerOffset,
        scale: scale,
        rotation: rotation,
      );
      for (var i = 0; i < calling.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = calling[i];
        if (_isRegistered(node, GestureCategory.zoom) && _containsIdentical(_callingByCategory[idx], node)) {
          node._zoomUpdate?.call(c, event);
        }
      }
      return;
    }

    final diff = _diffNodes(calling, newHits);
    _callingByCategory[idx] = newHits.isEmpty ? null : newHits;
    final gen = _categoryGenerations[idx];

    for (var i = 0; i < diff.removed.length; i++) {
      if (_categoryGenerations[idx] != gen) {
        return;
      }
      final node = diff.removed[i];
      if (_isRegistered(node, GestureCategory.zoom)) {
        node._zoomEnd?.call(c);
      }
    }

    if (diff.kept.isNotEmpty) {
      final updateEvent = GestureEvent(
        type: GestureType.zoomUpdate,
        rawEvent: e,
        focalPoint: centerOffset,
        scale: scale,
        rotation: rotation,
      );
      for (var i = 0; i < diff.kept.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.kept[i];
        if (_isRegistered(node, GestureCategory.zoom) && _containsIdentical(_callingByCategory[idx], node)) {
          node._zoomUpdate?.call(c, updateEvent);
        }
      }
    }

    if (diff.added.isNotEmpty) {
      final startEvent = GestureEvent(type: GestureType.zoomStart, rawEvent: e, focalPoint: centerOffset);
      for (var i = 0; i < diff.added.length; i++) {
        if (_categoryGenerations[idx] != gen) {
          return;
        }
        final node = diff.added[i];
        if (_isRegistered(node, GestureCategory.zoom) && _containsIdentical(_callingByCategory[idx], node)) {
          node._zoomStart?.call(c, startEvent);
        }
      }
    }
  }

  void onZoomEnd(Context c) {
    final idx = GestureCategory.zoom.index;
    _categoryGenerations[idx]++;
    final calling = _callingByCategory[idx];
    _callingByCategory[idx] = null;
    if (calling == null || calling.isEmpty) {
      return;
    }
    for (var i = 0; i < calling.length; i++) {
      final ele = calling[i];
      if (_isRegistered(ele, GestureCategory.zoom)) {
        ele._zoomEnd?.call(c);
      }
    }
  }

  List<GestureNode> _findHitNodes(Context c, Offset globalOffset, GestureCategory category) {
    final nodes = _nodesByCategory[category.index];
    if (nodes.isEmpty) {
      return _emptyNodes;
    }

    // _nodesByCategory 已按优先级与注册顺序排好序且写时复制，索引遍历零迭代器分配
    List<GestureNode>? hitList;
    for (var i = 0; i < nodes.length; i++) {
      final gesture = nodes[i];
      if (!gesture.hitTest(c, globalOffset)) {
        continue;
      }
      (hitList ??= <GestureNode>[]).add(gesture);
      if (gesture.intercept(c, globalOffset)) {
        break;
      }
    }
    return hitList ?? _emptyNodes;
  }

  static _NodeDiff _diffNodes(List<GestureNode>? oldList, List<GestureNode> newList) {
    if (oldList == null || oldList.isEmpty) {
      return _NodeDiff(removed: _emptyNodes, kept: _emptyNodes, added: newList);
    }
    if (newList.isEmpty) {
      return _NodeDiff(removed: oldList, kept: _emptyNodes, added: _emptyNodes);
    }

    List<GestureNode>? removed;
    List<GestureNode>? kept;
    List<GestureNode>? added;

    if (oldList.length <= 8 && newList.length <= 8) {
      for (var i = 0; i < oldList.length; i++) {
        final node = oldList[i];
        if (_containsIdentical(newList, node)) {
          (kept ??= <GestureNode>[]).add(node);
        } else {
          (removed ??= <GestureNode>[]).add(node);
        }
      }
      for (var i = 0; i < newList.length; i++) {
        final node = newList[i];
        if (!_containsIdentical(oldList, node)) {
          (added ??= <GestureNode>[]).add(node);
        }
      }
    } else {
      final newSet = Set<GestureNode>.identity()..addAll(newList);
      final oldSet = Set<GestureNode>.identity()..addAll(oldList);
      for (var i = 0; i < oldList.length; i++) {
        final node = oldList[i];
        if (newSet.contains(node)) {
          (kept ??= <GestureNode>[]).add(node);
        } else {
          (removed ??= <GestureNode>[]).add(node);
        }
      }
      for (var i = 0; i < newList.length; i++) {
        final node = newList[i];
        if (!oldSet.contains(node)) {
          (added ??= <GestureNode>[]).add(node);
        }
      }
    }

    return _NodeDiff(
      removed: removed ?? _emptyNodes,
      kept: kept ?? _emptyNodes,
      added: added ?? _emptyNodes,
    );
  }
}

final class _NodeDiff {
  final List<GestureNode> removed;
  final List<GestureNode> kept;
  final List<GestureNode> added;

  const _NodeDiff({
    required this.removed,
    required this.kept,
    required this.added,
  });
}

int _gestureNodeAutoIdSeed = 0;

typedef KeyEventListener<T extends KeyEvent> = KeyEventResult Function(Context c, T event);

class GestureNode implements Disposable {
  final Priority priority;
  final Fun3<Context, Offset, bool>? hintFun;
  final GestureDragBehavior dragBehavior;

  final int _order = _gestureNodeAutoIdSeed++;

  GestureNode({
    this.hintFun,
    this.priority = Priority.normal,
    this.dragBehavior = GestureDragBehavior.discardOnLeave,
  });

  bool hitTest(Context c, Offset globalOffset) {
    if (hintFun != null) {
      return hintFun!(c, globalOffset);
    }
    return false;
  }

  /// 是否拦截事件。仅在 [hitTest] 返回 true 后调用。
  /// 当返回 true 时：当前节点仍然会收到事件，但后续更低优先级节点将不再收到事件。
  bool intercept(Context c, Offset globalOffset) {
    return false;
  }

  @override
  void dispose() {}

  KeyEventListener<KeyDownEvent>? _keyDown;
  KeyEventListener<KeyUpEvent>? _keyUp;
  KeyEventListener<KeyRepeatEvent>? _keyRepeat;

  VoidFun2<Context, PointerEvent>? _point;

  GestureListener? _tap;
  GestureListener? _doubleTap;
  GestureListener? _longPressStart;
  GestureListener? _longPressUpdate;
  VoidFun1<Context>? _longPressEnd;

  GestureListener? _hoverStart;
  GestureListener? _hoverUpdate;
  GestureListener? _hoverEnd;

  GestureListener? _scrollStart;
  GestureListener? _scrollUpdate;
  GestureListener? _scrollEnd;

  GestureListener? _zoomStart;
  GestureListener? _zoomUpdate;
  VoidFun1<Context>? _zoomEnd;

  void clearGestureListener() {
    _keyDown = null;
    _keyUp = null;
    _keyRepeat = null;
    _point = null;
    _tap = null;
    _doubleTap = null;

    _longPressStart = null;
    _longPressUpdate = null;
    _longPressEnd = null;

    _hoverStart = null;
    _hoverUpdate = null;
    _hoverEnd = null;

    _scrollEnd = null;
    _scrollUpdate = null;
    _scrollStart = null;

    _zoomStart = null;
    _zoomUpdate = null;
    _zoomEnd = null;
  }

  int _getGestureSupportMask() {
    var mask = 0;
    if (_keyDown != null) {
      mask |= 1 << GestureCategory.keyDown.index;
    }
    if (_keyUp != null) {
      mask |= 1 << GestureCategory.keyUp.index;
    }
    if (_keyRepeat != null) {
      mask |= 1 << GestureCategory.keyRepeat.index;
    }
    if (_point != null) {
      mask |= 1 << GestureCategory.point.index;
    }
    if (_tap != null) {
      mask |= 1 << GestureCategory.tap.index;
    }
    if (_doubleTap != null) {
      mask |= 1 << GestureCategory.doubleTap.index;
    }
    if (_longPressStart != null || _longPressEnd != null || _longPressUpdate != null) {
      mask |= 1 << GestureCategory.longPress.index;
    }
    if (_hoverEnd != null || _hoverStart != null || _hoverUpdate != null) {
      mask |= 1 << GestureCategory.hover.index;
    }
    if (_scrollEnd != null || _scrollStart != null || _scrollUpdate != null) {
      mask |= 1 << GestureCategory.scroll.index;
    }
    if (_zoomStart != null || _zoomEnd != null || _zoomUpdate != null) {
      mask |= 1 << GestureCategory.zoom.index;
    }
    return mask;
  }

  Set<GestureCategory> getGestureSupportCategory() {
    final set = <GestureCategory>{};
    final mask = _getGestureSupportMask();
    for (final category in GestureCategory.values) {
      if ((mask & (1 << category.index)) != 0) {
        set.add(category);
      }
    }
    return set;
  }

  void registerPoint(VoidFun2<Context, PointerEvent> ls) {
    _point = ls;
  }

  void registerTap(GestureListener ls) {
    _tap = ls;
  }

  void registerDoubleTap(GestureListener ls) {
    _doubleTap = ls;
  }

  void registerLongPress(
    GestureListener s,
    GestureListener u,
    VoidFun1<Context> e,
  ) {
    _longPressStart = s;
    _longPressUpdate = u;
    _longPressEnd = e;
  }

  void registerHover(GestureListener s, GestureListener u, GestureListener e) {
    _hoverStart = s;
    _hoverUpdate = u;
    _hoverEnd = e;
  }

  void registerScroll(GestureListener s, GestureListener u, GestureListener e) {
    _scrollStart = s;
    _scrollUpdate = u;
    _scrollEnd = e;
  }

  void registerZoom(GestureListener s, GestureListener u, VoidFun1<Context> e) {
    _zoomStart = s;
    _zoomUpdate = u;
    _zoomEnd = e;
  }

  void registerKeyDown(KeyEventListener<KeyDownEvent> d) {
    _keyDown = d;
  }

  void registerKeyUp(KeyEventListener<KeyUpEvent> u) {
    _keyUp = u;
  }

  void registerKeyRepeat(KeyEventListener<KeyRepeatEvent> r) {
    _keyRepeat = r;
  }
}

int _compareGestureNode(GestureNode a, GestureNode b) {
  final r = b.priority.compareTo(a.priority); // 高优先级在前
  if (r != 0) {
    return r;
  }
  // 同优先级保持稳定注册顺序
  return a._order.compareTo(b._order);
}

typedef GestureListener = void Function(Context c, GestureEvent);

enum GestureDragBehavior { discardOnLeave, captureOnStart }

enum GestureCategory {
  keyDown,
  keyUp,
  keyRepeat,
  point,
  tap,
  doubleTap,
  longPress,
  scroll,
  zoom,
  hover,
}
