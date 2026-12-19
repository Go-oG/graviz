import 'dart:ui';

import 'package:graviz/graviz.dart';

class CoordPanInteraction extends Interaction {
  final bool enableXDrag;
  final bool enableYDrag;
  final bool xFling;
  final bool yFling;

  CoordView? _activeCoord;
  late final _panCoalescer = createFrameCoalescer<Offset>(
    callback: (delta) {
      final coord = _activeCoord;
      if (coord == null || coord.isDisposed || delta == Offset.zero) {
        return;
      }
      _applyPanToCoord(coord, delta);
    },
    merge: (prev, next) => prev + next,
  );

  CoordPanInteraction({
    super.enable,
    super.priority,
    this.enableXDrag = true,
    this.enableYDrag = false,
    this.xFling = false,
    this.yFling = false,
    super.dragBehavior = GestureDragBehavior.captureOnStart,
  }) : super(events: const [TriggerEvent.drag]);

  @override
  void onDeactivate(Context? context) {
    _stopActiveFling();
    _clearState();
  }

  @override
  bool hitTest(Context c, Offset globalOffset) => findTopCoord(c, globalOffset) != null;

  @override
  void onScrollStart(Context c, GestureEvent event) {
    _panCoalescer.cancel();
    final coord = findTopCoord(c, event.position);
    if (coord == null) {
      _clearState();
      return;
    }
    coord.stopAllFling();
    _activeCoord = coord;
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    if (event.isScrollWheel) {
      return;
    }
    final coord = _activeCoord;
    if (coord == null || coord.isDisposed) {
      return;
    }
    if (event.delta == Offset.zero) {
      return;
    }
    _panCoalescer.call(event.delta);
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    _panCoalescer.flush();
    final coord = _activeCoord;
    _onPanEnd(coord, event);
    _clearState();
  }

  void _onPanEnd(CoordView? view, GestureEvent event) {
    if (view == null || view.isDisposed) {
      return;
    }
    if (!(xFling || yFling)) {
      return;
    }

    final coord = view.coord;
    final velocity = event.velocity.pixelsPerSecond;
    if (coord.flingBehavior == FlingBehavior.none || velocity == Offset.zero) {
      return;
    }

    final vx = enableXDrag && xFling ? velocity.dx : 0.0;
    final vy = enableYDrag && yFling ? velocity.dy : 0.0;
    if (vx == 0 && vy == 0) {
      return;
    }
    dispatchAction(CoordFlingAction(coord: coord, xSpeed: vx, ySpeed: vy));
  }

  void _stopActiveFling() {
    final coord = _activeCoord;
    if (coord != null && !coord.isDisposed) {
      coord.stopAllFling();
    }
  }

  void _clearState() {
    _activeCoord = null;
  }

  void _applyPanToCoord(CoordView coord, Offset delta) {
    double? x;
    double? y;

    // 乘以 -1 与 viewport 的内容滚动方向对齐
    if (enableXDrag) {
      x = -delta.dx;
    }
    if (enableYDrag) {
      y = -delta.dy;
    }
    dispatchAction(CoordScrollAction(coord: coord.coord, scrollX: x, scrollY: y, scrollTo: false));
  }
}
