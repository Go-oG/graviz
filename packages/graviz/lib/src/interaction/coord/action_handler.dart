import 'dart:math' as math;

import 'package:graviz/graviz.dart';

class CoordActionHandler extends ActionHandler {
  CoordView? _ownerView;

  CoordActionHandler(this._ownerView);

  void bind() {
    _ownerView?.addDispose(_ownerView!.context.actionDispatcher.addHandler(this));
  }

  @override
  void dispose() {
    _ownerView = null;
    super.dispose();
  }

  @override
  int get priority => Priority.highest;

  @override
  List<Type> get supportActionType => [
    CoordScrollAction,
    CoordScrollToDataAction,
    CoordZoomAction,
    CoordZoomToRangeAction,
    CoordFlingAction,
  ];

  Coord get coord => _ownerView!.coord;

  @override
  bool canHandleAction(Context c, CoordAction action) {
    if (_ownerView == null) {
      return false;
    }
    return identical(action.coord, coord) || action.coord == coord;
  }

  @override
  HandleResult handleAction(Context c, CoordAction action) {
    if (_ownerView == null) {
      return HandleResult.continuance;
    }
    final changed = switch (action) {
      CoordScrollAction a => _handleScrollAction(c, a),
      CoordScrollToDataAction a => _handleScrollToDataAction(c, a),
      CoordZoomAction a => _handleZoomAction(c, a),
      CoordZoomToRangeAction a => _handleZoomToRangeAction(c, a),
      CoordFlingAction a => _handleFling(c, a),
      CoordIndicatorAction() => false,
    };

    return changed ? HandleResult.stopped : HandleResult.continuance;
  }

  bool _handleScrollAction(Context c, CoordScrollAction action) {
    final view = _ownerView;
    if (view == null) {
      return false;
    }

    final sx = action.scrollX;
    final sy = action.scrollY;
    if (sx == null && sy == null) {
      return false;
    }

    var changed = false;
    view.viewport.batch(() {
      if (sx != null && sx.isFinite) {
        final vp = view.xViewPort;
        changed = (action.scrollTo ? vp.scrollTo(sx) : vp.scrollByView(sx)) || changed;
      }
      if (sy != null && sy.isFinite) {
        final vp = view.yViewPort;
        changed = (action.scrollTo ? vp.scrollTo(sy) : vp.scrollByView(sy)) || changed;
      }
    });

    return changed;
  }

  bool _handleScrollToDataAction(Context c, CoordScrollToDataAction action) {
    final view = _ownerView;
    if (view == null) {
      return false;
    }
    return view.viewportOf(action.direction).scrollToData(action.data, center: action.center);
  }

  bool _handleFling(Context c, CoordFlingAction action) {
    final view = _ownerView;
    if (view == null) {
      return false;
    }

    final vx = action.xSpeed.isFinite ? action.xSpeed : 0.0;
    final vy = action.ySpeed.isFinite ? action.ySpeed : 0.0;
    if (vx == 0 && vy == 0) {
      return false;
    }

    view.stopAllFling();

    if (vx != 0 && vy != 0) {
      // 双向惯性合并到单一模拟与单次 viewport.batch，避免每帧触发两次重绘
      final speed = math.sqrt(vx * vx + vy * vy);
      final ux = vx / speed;
      final uy = vy / speed;
      view.startFling(speed, (_, diff) {
        return view.viewport.batch(() {
          final cx = view.xViewPort.scrollByView(-diff * ux);
          final cy = view.yViewPort.scrollByView(-diff * uy);
          return cx || cy;
        });
      });
      return true;
    }

    if (vx != 0) {
      view.startFling(vx, (_, diff) => view.xViewPort.scrollByView(-diff));
    } else {
      view.startFling(vy, (_, diff) => view.yViewPort.scrollByView(-diff));
    }
    return true;
  }

  bool _handleZoomAction(Context c, CoordZoomAction action) {
    final view = _ownerView;
    if (view == null) {
      return false;
    }
    final sx = action.scaleXDelta;
    final sy = action.scaleYDelta;
    final zoomX = sx.isFinite && sx > 0 && sx != 1;
    final zoomY = sy.isFinite && sy > 0 && sy != 1;
    if (!zoomX && !zoomY) {
      return false;
    }
    var changed = false;
    view.viewport.batch(() {
      if (zoomX) {
        final vp = view.xViewPort;
        changed = vp.zoomAtView(vp.zoom * sx, action.localPoint.dx) || changed;
      }
      if (zoomY) {
        final vp = view.yViewPort;
        changed = vp.zoomAtView(vp.zoom * sy, action.localPoint.dy) || changed;
      }
    });
    return changed;
  }

  bool _handleZoomToRangeAction(Context c, CoordZoomToRangeAction action) {
    final view = _ownerView;
    if (view == null) {
      return false;
    }
    final viewport = view.viewportOf(action.direction);
    return view.viewport.batch(() {
      if (action.expandMaxZoom) {
        InteractionUtil.expandViewportMaxZoom(viewport, action.range);
      }
      return viewport.zoomToRange(action.range);
    });
  }
}
