import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';

class ElementListenerInteraction extends Interaction {
  ElementListenerInteraction({required super.events, super.enable = true});

  @override
  void onPoint(Context c, PointerEvent event) {
    final elements = _hitElements(c, event.localPosition);
    dispatchEvent(
      ElementGestureEvent(
        elementList: elements,
        event: GestureEvent(type: GestureType.point, rawEvent: event),
      ),
    );
  }

  @override
  void onTap(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onDoubleTap(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onHoverStart(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onHoverUpdate(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    dispatchEvent(ElementGestureEvent(elementList: const [], event: event));
  }

  @override
  void onLongPressStart(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onLongPressUpdate(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onScrollStart(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    _dispatchHit(c, event);
  }

  @override
  void onZoomStart(Context c, GestureEvent event) {
    _dispatchHit(c, event, position: event.focalPoint);
  }

  @override
  void onZoomUpdate(Context c, GestureEvent event) {
    _dispatchHit(c, event, position: event.focalPoint);
  }

  void _dispatchHit(Context c, GestureEvent event, {Offset? position}) {
    final elements = _hitElements(c, position ?? event.position);
    dispatchEvent(ElementGestureEvent(elementList: elements, event: event));
  }

  List<Element> _hitElements(Context c, Offset position) {
    List<Element>? result;
    for (final view in c.viewManager.markViewMap.values) {
      if (!view.isInteractive || !view.hasSize) {
        continue;
      }
      final box = view.globalBox;
      if (position.dx < box.left || position.dx > box.right || position.dy < box.top || position.dy > box.bottom) {
        continue;
      }
      final local = view.globalToLocal(position, includeScroll: true);
      final hit = view.hitTestElements(local);
      if (hit.isEmpty) {
        continue;
      }
      result ??= <Element>[];
      result.addAll(hit);
    }
    return result ?? const [];
  }
}
