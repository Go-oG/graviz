import 'dart:ui';

import 'package:graviz/graviz.dart';

class ElementHoverScale extends Interaction {
  static const _scaleState = NodeState.active;
  final double hoverScaleRatio;
  final Map<MarkView, _ScaledEntry> _scaledElements = Map<MarkView, _ScaledEntry>.identity();
  late final FrameCoalescer<(Context, Offset)> _hoverCoalescer = FrameCoalescer(
    callback: (payload) {
      if (isDisposed || !enable) {
        return;
      }
      _handle(payload.$1, payload.$2);
    },
  );

  ElementHoverScale({
    super.enable,
    super.events = const [TriggerEvent.hover],
    this.hoverScaleRatio = 1.2,
  });

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _hoverCoalescer.cancel();
      _clearScaledViews();
    }
  }

  @override
  void onHoverStart(Context c, GestureEvent event) => _hoverCoalescer.call((c, event.position));

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _hoverCoalescer.call((c, event.position));

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    _hoverCoalescer.cancel();
    _clearScaledViews();
  }

  void _handle(Context c, Offset globalPos) {
    final hitViews = searchMarkViews(c, globalPos);
    final handledViews = Set<MarkView>.identity();
    bool hasHit = false;

    for (final view in hitViews) {
      final local = view.globalToLocal(globalPos, includeScroll: true);
      final hitElement = view.hitTestElement(local);

      if (hitElement == null || hitElement is! MarkElement || hitElement.removed) {
        _clearStates(view);
        continue;
      }

      hasHit = true;
      handledViews.add(view);
      final oldEntry = _scaledElements[view];
      if (oldEntry != null && identical(oldEntry.element, hitElement)) {
        continue;
      }

      final dirty = <Rect>[];
      if (oldEntry != null) {
        _restoreScaleState(oldEntry, dirty);
      }
      _scaledElements.remove(view);
      final entry = _applyScaleState(hitElement, dirty);
      repaintDirty(view, dirty);
      if (entry != null) {
        _scaledElements[view] = entry;
      }
    }

    _clearScaledViews(except: hasHit ? handledViews : const {});
  }

  void _clearStates(MarkView view, {bool skipDetached = false}) {
    final entry = _scaledElements.remove(view);
    if (entry == null) {
      return;
    }

    final dirty = <Rect>[];
    _restoreScaleState(entry, dirty);
    if (!skipDetached || (view.parent != null && !view.isDisposed)) {
      if (view.parent != null && !view.isDisposed) {
        repaintDirty(view, dirty);
      }
    }
  }

  void _clearScaledViews({Set<MarkView> except = const {}, bool skipDetached = false}) {
    if (_scaledElements.isEmpty) {
      return;
    }
    final staleViews = _scaledElements.keys.where((view) => !except.contains(view)).toList(growable: false);
    for (final view in staleViews) {
      _clearStates(view, skipDetached: skipDetached);
    }
  }

  _ScaledEntry? _applyScaleState(MarkElement element, List<Rect> dirty) {
    final shape = element.shape;
    if (shape is EmptyShape) {
      return null;
    }
    final oldBounds = element.paintBounds;
    final origScaleX = shape.scaleX;
    final origScaleY = shape.scaleY;
    final ratio = hoverScaleRatio.isFinite && hoverScaleRatio > 0 ? hoverScaleRatio : 1.0;

    final stateAdded = element.addState(_scaleState);
    final scaled = ratio != 1.0;
    if (scaled) {
      shape.setScale(origScaleX * ratio, origScaleY * ratio);
    }
    if (!stateAdded && !scaled) {
      return null;
    }
    dirty.add(oldBounds.expandToInclude(element.paintBounds));
    return _ScaledEntry(
      element: element,
      shape: shape,
      origScaleX: origScaleX,
      origScaleY: origScaleY,
      addedState: stateAdded,
    );
  }

  void _restoreScaleState(_ScaledEntry entry, List<Rect> dirty) {
    final element = entry.element;
    final hasShape = element.shape is! EmptyShape;
    final oldBounds = hasShape ? element.paintBounds : null;
    var changed = false;

    if (identical(element.shape, entry.shape)) {
      if (entry.shape.scaleX != entry.origScaleX || entry.shape.scaleY != entry.origScaleY) {
        entry.shape.setScale(entry.origScaleX, entry.origScaleY);
        changed = true;
      }
    }
    if (entry.addedState) {
      changed = element.removeState(_scaleState) || changed;
    }
    if (changed && oldBounds != null) {
      final nextBounds = element.shape is! EmptyShape ? element.paintBounds : oldBounds;
      dirty.add(oldBounds.expandToInclude(nextBounds));
    }
  }

  @override
  void onDetach(Context context) {
    _hoverCoalescer.cancel();
    _clearScaledViews(skipDetached: true);
    super.onDetach(context);
  }
}

final class _ScaledEntry {
  final MarkElement element;
  final Shape shape;
  final double origScaleX;
  final double origScaleY;
  final bool addedState;

  const _ScaledEntry({
    required this.element,
    required this.shape,
    required this.origScaleX,
    required this.origScaleY,
    required this.addedState,
  });
}
