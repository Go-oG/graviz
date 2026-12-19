import 'dart:ui';

import 'package:graviz/graviz.dart';

class ElementHoverScale extends Interaction {
  static const _scaleState = NodeState.active;
  final double hoverScaleRatio;

  /// 同一个图层内返回相同非空键的图元一起缩放，只有指针下的图元进入 active 状态。
  final Object? Function(Datum datum)? groupBy;

  /// 图层局部坐标。默认扇区围绕圆心，其余图形保留原有锚点。
  final Offset? Function(MarkElement element)? transformOrigin;

  final _scaledElements = Map<MarkView, List<_ScaledEntry>>.identity();
  late final _hoverCoalescer = createFrameCoalescer<(Context, Offset)>(
    callback: (payload) => _handle(payload.$1, payload.$2),
  );

  ElementHoverScale({
    super.enable,
    super.events = const [TriggerEvent.hover],
    this.hoverScaleRatio = 1.2,
    this.groupBy,
    this.transformOrigin,
  });

  @override
  void onDeactivate(Context? context) => _clearScaledViews();

  @override
  void onHoverStart(Context c, GestureEvent event) => _hoverCoalescer.call((c, event.position));

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _hoverCoalescer.call((c, event.position));

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    _hoverCoalescer.cancel();
    _clearScaledViews();
  }

  Object? _key(MarkElement element) => switch (element) {
    LeafElement() => groupBy?.call(element.datum),
    ElementGroup() => element.elementList.isEmpty ? null : groupBy?.call(element.elementList.first.datum),
    _ => null,
  };

  void _handle(Context c, Offset globalPos) {
    final hitViews = searchMarkViews(c, globalPos);
    final handledViews = Set<MarkView>.identity();
    for (final view in hitViews) {
      final hit = view.hitTestElement(view.globalToLocal(globalPos, includeScroll: true));
      if (hit is! MarkElement || hit.removed) continue;
      handledViews.add(view);
      final previous = _scaledElements[view];
      if (previous != null &&
          identical(previous.first.element, hit) &&
          previous.every((e) => !e.element.removed && identical(e.element.shape, e.shape))) {
        continue;
      }

      final dirty = <Rect>[];
      _restoreView(view, dirty);
      final key = _key(hit);
      final entries = [
        ?_applyScaleState(hit, dirty, active: true),
        if (key != null)
          for (final other in view.getAllElements().whereType<MarkElement>())
            if (!identical(other, hit) && !other.removed && _key(other) == key)
              ?_applyScaleState(other, dirty, active: false),
      ];
      if (entries.isNotEmpty) _scaledElements[view] = entries;
      repaintDirty(view, dirty);
    }
    _clearScaledViews(except: handledViews);
  }

  void _restoreView(MarkView view, List<Rect> dirty) {
    final previous = _scaledElements.remove(view);
    if (previous == null) return;
    for (final entry in previous) {
      _restoreScaleState(entry, dirty);
    }
  }

  void _clearScaledViews({Set<MarkView> except = const {}}) {
    for (final view in _scaledElements.keys.toList()) {
      if (except.contains(view)) continue;
      final dirty = <Rect>[];
      _restoreView(view, dirty);
      if (!view.isDisposed && view.parent != null) repaintDirty(view, dirty);
    }
  }

  _ScaledEntry? _applyScaleState(MarkElement element, List<Rect> dirty, {required bool active}) {
    final shape = element.shape;
    if (shape is EmptyShape) {
      return null;
    }
    final oldBounds = element.paintBounds;
    final origin = shape.transformOrigin;
    final origScaleX = shape.scaleX;
    final origScaleY = shape.scaleY;
    final ratio = hoverScaleRatio.isFinite && hoverScaleRatio > 0 ? hoverScaleRatio : 1.0;

    final stateAdded = active && element.addState(_scaleState);
    final scaled = ratio != 1.0;
    if (scaled) {
      final boundary = element.boundary;
      shape.transformOrigin = transformOrigin?.call(element) ?? (boundary is PolarBoundary ? boundary.center : origin);
      shape.setScale(origScaleX * ratio, origScaleY * ratio);
    }
    if (!stateAdded && !scaled) {
      return null;
    }
    dirty.add(oldBounds.expandToInclude(element.paintBounds));
    return _ScaledEntry(
      element: element,
      shape: shape,
      origin: origin,
      origScaleX: origScaleX,
      origScaleY: origScaleY,
      addedState: stateAdded,
    );
  }

  void _restoreScaleState(_ScaledEntry entry, List<Rect> dirty) {
    final element = entry.element;
    final oldBounds = InteractionUtil.elementBoundsOf(element);
    var changed = false;

    if (identical(element.shape, entry.shape)) {
      if (entry.shape.transformOrigin != entry.origin) {
        entry.shape.transformOrigin = entry.origin;
        changed = true;
      }
      if (entry.shape.scaleX != entry.origScaleX || entry.shape.scaleY != entry.origScaleY) {
        entry.shape.setScale(entry.origScaleX, entry.origScaleY);
        changed = true;
      }
    }
    if (entry.addedState) {
      changed = element.removeState(_scaleState) || changed;
    }
    if (changed) {
      final dirtyRect = InteractionUtil.unionDirtyBounds(oldBounds, InteractionUtil.elementBoundsOf(element));
      if (dirtyRect != null) dirty.add(dirtyRect);
    }
  }
}

final class _ScaledEntry {
  final MarkElement element;
  final Shape shape;
  final Offset? origin;
  final double origScaleX;
  final double origScaleY;
  final bool addedState;

  const _ScaledEntry({
    required this.element,
    required this.shape,
    required this.origin,
    required this.origScaleX,
    required this.origScaleY,
    required this.addedState,
  });
}
