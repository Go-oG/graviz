import 'dart:ui';

import 'package:graviz/graviz.dart';

class CoordZoomInteraction extends Interaction {
  final bool enableX;
  final bool enableY;
  final bool allowLessOne;
  CoordView? _activeCoord;
  double _lastScale = 1;
  late final FrameCoalescer<GestureEvent> _zoomCoalescer = FrameCoalescer(
    callback: (event) {
      final coord = _activeCoord;
      if (isDisposed || !enable || coord == null || coord.isDisposed) {
        return;
      }
      _applyZoomToCoord(coord, event);
    },
  );

  CoordZoomInteraction({super.enable, this.enableX = true, this.enableY = false, this.allowLessOne = false})
    : super(events: [TriggerEvent.zoom]);

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _zoomCoalescer.cancel();
      _clearState();
    }
  }

  @override
  void onDetach(Context context) {
    _zoomCoalescer.cancel();
    _clearState();
    super.onDetach(context);
  }

  @override
  bool hitTest(Context c, Offset globalOffset) {
    return _findZoomableCoord(c, globalOffset) != null;
  }

  @override
  void onZoomStart(Context c, GestureEvent event) {
    _zoomCoalescer.cancel();
    final coord = _findZoomableCoord(c, event.focalPoint);
    if (coord == null) {
      _clearState();
      return;
    }
    coord.stopAllFling();
    _activeCoord = coord;
    _lastScale = 1;
  }

  @override
  void onZoomUpdate(Context c, GestureEvent event) {
    if (_activeCoord == null || _activeCoord!.isDisposed) {
      return;
    }
    _zoomCoalescer.call(event);
  }

  @override
  void onZoomEnd(Context c) {
    _zoomCoalescer.flush();
    _clearState();
  }

  void _clearState() {
    _activeCoord = null;
    _lastScale = 1;
  }

  CoordView? _findZoomableCoord(Context c, Offset globalOffset) {
    return findTopCoord(c, globalOffset);
  }

  void _applyZoomToCoord(CoordView coord, GestureEvent event) {
    final coordLocal = coord.globalToLocal(event.focalPoint, includeScroll: false);
    final viewLocal = coord.coordLocalToViewLocal(coordLocal);
    final xMax = coord.xViewPort.viewSize > 0 ? coord.xViewPort.viewSize : 0.0;
    final yMax = coord.yViewPort.viewSize > 0 ? coord.yViewPort.viewSize : 0.0;
    final localPoint = Offset(
      viewLocal.dx.isFinite ? viewLocal.dx.clamp(0.0, xMax) : 0.0,
      viewLocal.dy.isFinite ? viewLocal.dy.clamp(0.0, yMax) : 0.0,
    );
    final scaleDelta = _resolveScaleDelta(event);
    if (scaleDelta == 1) {
      return;
    }
    final x = enableX ? _clampAxisDelta(coord.xViewPort, scaleDelta) : 1.0;
    final y = enableY ? _clampAxisDelta(coord.yViewPort, scaleDelta) : 1.0;
    if (x == 1.0 && y == 1.0) {
      return;
    }
    dispatchAction(CoordZoomAction(coord: coord.coord, scaleXDelta: x, scaleYDelta: y, localPoint: localPoint));
  }

  double _clampAxisDelta(Viewport viewport, double delta) {
    if (allowLessOne) {
      return delta;
    }
    final targetZoom = viewport.zoom * delta;
    if (targetZoom < 1.0) {
      return viewport.zoom > 0 ? 1.0 / viewport.zoom : 1.0;
    }
    return delta;
  }

  double _resolveScaleDelta(GestureEvent event) {
    final scale = event.scale;
    if (!scale.isFinite || scale <= 0) {
      return 1;
    }
    final delta = scale / _lastScale;
    _lastScale = scale;
    if (!delta.isFinite || delta <= 0) {
      return 1;
    }
    return delta;
  }
}
