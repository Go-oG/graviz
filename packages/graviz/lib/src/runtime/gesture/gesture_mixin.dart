import 'package:flutter/gestures.dart';
import 'package:graviz/graviz.dart';

mixin ViewGestureMixin on ViewNode {
  GestureNode? _node;

  GestureNode get gestureNode => _node ??= onBuildGestureNode();

  @override
  void dispose() {
    final node = _node;
    if (node != null) {
      context.gestureDispatcher.removeGestureNode(node);
      node.clearGestureListener();
      _node = null;
    }
    super.dispose();
  }

  GestureNode onBuildGestureNode() {
    return GestureNode(hintFun: hitTest, priority: Priority.normal);
  }

  bool hitTest(Context c, Offset globalOffset) {
    if (isNodeDisposed || !hasSize || !isInteractive) {
      return false;
    }
    final offset = globalToLocal(globalOffset, includeScroll: false);
    return offset.dx >= 0 && offset.dx <= width && offset.dy >= 0 && offset.dy <= height;
  }

  void registerGesturePoint() {
    gestureNode.registerPoint((c, o) {
      onGesturePoint(o);
    });
    _registerGesture();
  }

  void registerGestureTap() {
    gestureNode.registerTap((c, e) {
      onGestureTap(e);
    });
    _registerGesture();
  }

  void registerGestureDoubleTap() {
    gestureNode.registerDoubleTap((c, e) {
      onGestureDoubleTap(e);
    });
    _registerGesture();
  }

  void registerGestureLongPress() {
    gestureNode.registerLongPress(
      (c, e) {
        onGestureLongPressStart(e);
      },
      (c, e) {
        onGestureLongPressUpdate(e);
      },
      (c) {
        onGestureLongPressEnd();
      },
    );
    _registerGesture();
  }

  void registerGestureHover() {
    gestureNode.registerHover(
      (c, e) {
        onGestureHoverStart(e);
      },
      (c, e) {
        onGestureHoverUpdate(e);
      },
      (c, e) {
        onGestureHoverEnd(e);
      },
    );
    _registerGesture();
  }

  void registerGestureScroll() {
    gestureNode.registerScroll(
      (c, e) {
        onGestureScrollStart(e);
      },
      (c, e) {
        onGestureScrollUpdate(e);
      },
      (c, e) {
        onGestureScrollEnd(e);
      },
    );
    _registerGesture();
  }

  void registerGestureZoom() {
    gestureNode.registerZoom(
      (c, e) {
        onGestureZoomStart(e);
      },
      (c, e) {
        onGestureZoomUpdate(e);
      },
      (c) {
        onGestureZoomEnd();
      },
    );
    _registerGesture();
  }

  void _registerGesture() {
    context.gestureDispatcher.addGestureNode(this);
  }

  /// ======== 手势回调 ===============

  void onGesturePoint(PointerEvent event) {}

  void onGestureTap(GestureEvent event) {}

  void onGestureDoubleTap(GestureEvent event) {}

  void onGestureHoverStart(GestureEvent event) {}

  void onGestureHoverUpdate(GestureEvent event) {}

  void onGestureHoverEnd(GestureEvent event) {}

  void onGestureLongPressStart(GestureEvent event) {}

  void onGestureLongPressUpdate(GestureEvent event) {}

  void onGestureLongPressEnd() {}

  void onGestureScrollStart(GestureEvent event) {}

  void onGestureScrollUpdate(GestureEvent event) {}

  void onGestureScrollEnd(GestureEvent event) {}

  void onGestureZoomStart(GestureEvent event) {}

  void onGestureZoomUpdate(GestureEvent event) {}

  void onGestureZoomEnd() {}
}
